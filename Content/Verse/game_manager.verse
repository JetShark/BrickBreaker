using { /Fortnite.com/Devices }
using { /Fortnite.com/Playspaces }
using { /Verse.org/SceneGraph }
using { /Verse.org/Simulation }

# Milestone 1 bootstrap manager.
# Discovers placed PF_BoardSlot entities (slot 0 for M1; ready for slots 0..3 in M6),
# listens for player joins/leaves, and binds each player's camera to an isolated board slot.
game_manager<public> := class(creative_device):

    # Editable toggle: M1 defaults to assigning slot 0 only; flip false/4 when testing M6.
    @editable
    MaxActiveSlots : int = 1

    # Registered board slot components sorted by SlotIndex.
    var BoardSlots : []board_slot_component = array{}

    # Active player -> assigned slot index mapping.
    var PlayerSlotMap : [player]int = map{}

    OnBegin<override>()<suspends> : void =
        Playspace := GetPlayspace()
        DiscoverBoardSlots()

        # Subscribe before binding already-connected players so no join event is missed.
        Playspace.PlayerAddedEvent().Subscribe(OnPlayerJoined)
        Playspace.PlayerRemovedEvent().Subscribe(OnPlayerLeft)

        for (ExistingPlayer : Playspace.GetPlayers()):
            OnPlayerJoined(ExistingPlayer)

    # Locate all board_slot_component instances in the Scene Graph simulation tree.
    DiscoverBoardSlots() : void =
        if (SimEntity := GetSimulationEntity[]):
            Found := SimEntity.FindDescendantComponents(board_slot_component)
            var Collected : []board_slot_component = array{}
            for (SlotComp : Found):
                if (SlotComp.SlotIndex >= 0 and SlotComp.SlotIndex < board_coords.MaxBoardSlots):
                    SlotComp.PlaceAtSlotOrigin()
                    set Collected += array{SlotComp}
            set BoardSlots = Collected
            Print("[BrickBreaker] Discovered {BoardSlots.Length} board slot(s).")
        else:
            Print("[BrickBreaker] WARNING: Could not access simulation entity for slot discovery.")

    # Assign the first available slot (up to MaxActiveSlots) and bind camera.
    OnPlayerJoined(JoiningPlayer:player) : void =
        if (PlayerSlotMap[JoiningPlayer]):
            return

        for (SlotComp : BoardSlots):
            if (SlotComp.SlotIndex < MaxActiveSlots and SlotComp.IsAvailable()?):
                Bound := SlotComp.BindPlayer(JoiningPlayer)
                if (Bound?):
                    if (set PlayerSlotMap[JoiningPlayer] = SlotComp.SlotIndex):
                        Print("[BrickBreaker] Bound player to board slot {SlotComp.SlotIndex}.")
                        return
                else:
                    Print("[BrickBreaker] WARNING: Failed to bind camera for slot {SlotComp.SlotIndex}.")

    # Release the departing player's slot so it can be recycled cleanly.
    OnPlayerLeft(LeavingPlayer:player) : void =
        if (AssignedIndex := PlayerSlotMap[LeavingPlayer]):
            for (SlotComp : BoardSlots):
                if (SlotComp.SlotIndex = AssignedIndex):
                    SlotComp.ReleasePlayer()
                    Print("[BrickBreaker] Released board slot {AssignedIndex}.")
            var UpdatedMap : [player]int = map{}
            for (Key -> Value : PlayerSlotMap, Key <> LeavingPlayer):
                if (set UpdatedMap[Key] = Value) {}
            set PlayerSlotMap = UpdatedMap
