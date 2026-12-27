using { /Fortnite.com/Characters }
using { /Verse.org/SceneGraph }
using { /Verse.org/Simulation }
using { /Verse.org/SpatialMath }

# Scene Graph component attached to the PF_BoardSlot prefab root.
# Configures the slot's orthographic_camera_component to frame the 800 x 900
# logical playfield cleanly on a 16:9 viewport and binds/releases a player camera.
board_slot_component<public> := class<final_super>(component):

    # Logical slot index (0..3); spaces boards 100 m apart when positioned by game_manager.
    @editable
    SlotIndex<public> : int = 0

    # Priority used when pushing this board's orthographic camera to the player's director.
    @editable
    CameraPriority<public> : int = 100

    # Cached references discovered on simulation start.
    var CachedOrthoCamera : ?orthographic_camera_component = false
    var ActiveOwner : ?player = false
    var ActiveCameraHandle : ?cancelable = false

    # Configure camera projection width and validate coordinate round-trip math on startup.
    OnSimulate<override>()<suspends> : void =
        if (OrthoCam := FindOrthoCamera[]):
            set CachedOrthoCamera = option{OrthoCam}
            ConfigureCamera(OrthoCam)

        # Verify logical <-> local world round-trip within 0.01 logical units.
        IsValid := board_coords.RunRoundTripSelfCheck(0.01)
        if (not IsValid?):
            Print("[BrickBreaker] WARNING: board_coords round-trip check failed on slot {SlotIndex}.")

    # Locate the orthographic_camera_component on this entity or any child entity.
    FindOrthoCamera()<decides><transacts> : orthographic_camera_component =
        if (DirectCam := Entity.GetComponent[orthographic_camera_component]):
            DirectCam
        else:
            var FirstCam : ?orthographic_camera_component = false
            for (ChildCam : Entity.FindDescendantComponents(orthographic_camera_component)):
                if (not FirstCam?):
                    set FirstCam = option{ChildCam}
            FirstCam?

    # Set orthographic width and near plane so the full 800x900 board + margins fit cleanly at 16:9.
    ConfigureCamera(OrthoCam:orthographic_camera_component) : void =
        TargetWidth := board_coords.DefaultOrthoWidthCm()
        set OrthoCam.OrthographicProjectionWidth = TargetWidth

    # Return whether this slot is currently unoccupied.
    IsAvailable<public>()<transacts> : logic =
        if (ActiveOwner?):
            false
        else:
            true

    # Position this slot root at its isolated world-space origin (SlotIndex * 100 m spacing).
    PlaceAtSlotOrigin<public>() : void =
        if (TransformComp := Entity.GetComponent[transform_component]):
            Current := TransformComp.GlobalTransform
            set TransformComp.GlobalTransform = transform:
                Translation := board_coords.SlotWorldOrigin(SlotIndex)
                Rotation := Current.Rotation
                Scale := Current.Scale

    # Bind the joining player's camera director to this slot's orthographic camera.
    BindPlayer<public>(TargetPlayer:player) : logic =
        if (OrthoCam := CachedOrthoCamera?):
            ReleasePlayer()
            for (Director : TargetPlayer.FindDescendantComponents(camera_director_component)):
                if (Handle := Director.AddCamera[OrthoCam, CameraPriority]):
                    set ActiveCameraHandle = option{Handle}
                    set ActiveOwner = option{TargetPlayer}
                    return true
        else if (FoundCam := FindOrthoCamera[]):
            set CachedOrthoCamera = option{FoundCam}
            ConfigureCamera(FoundCam)
            return BindPlayer(TargetPlayer)
        false

    # Detach the current player's camera handle and mark this slot available again.
    ReleasePlayer<public>() : void =
        if (Handle := ActiveCameraHandle?):
            Handle.Cancel()
        set ActiveCameraHandle = false
        set ActiveOwner = false
