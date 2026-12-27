using { /Verse.org/SpatialMath }

# Canonical 2D logical board space and LUF local-world coordinate conversion.
# Coordinate convention (top-down):
#   Origin (0, 0)     -> top-left corner of the playfield
#   (800, 900)        -> bottom-right corner / open drain line
#   Paddle baseline   -> y = 820
#   Camera faces +Forward from Forward = -CameraDistanceCm, so:
#     +Left    is screen-left   (LogicalX decreases)
#     +Up      is screen-up     (LogicalY decreases)
#     -Forward is closer to camera (render sorting depth)
board_coords<public> := module:

    # Logical playfield dimensions (specification.md Section 5.1).
    BoardWidth<public> : float = 800.0
    BoardHeight<public> : float = 900.0
    BoardHalfWidth<public> : float = 400.0
    BoardHalfHeight<public> : float = 450.0

    # Key vertical anchors (top-down logical coordinates).
    DrainLineY<public> : float = 900.0
    PaddleBaselineY<public> : float = 820.0

    # Brick grid dimensions (12 cols x 10 rows occupying upper ~62% of playfield).
    BrickCols<public> : int = 12
    BrickRows<public> : int = 10
    BrickGridTopY<public> : float = 56.0
    BrickGridHeight<public> : float = 500.0 # ~55.6% (+ top margin = ~61.8% bottom edge at y = 556)
    BrickGridLeftX<public> : float = 20.0
    BrickGridWidth<public> : float = 760.0

    # Visual scale: 1.0 logical unit == 1.0 cm in local board space (8 m x 9 m board).
    CmPerLogicalUnit<public> : float = 1.0

    # Vertical padding (top + bottom border wall margins) so borders never clip at 16:9.
    BoardVerticalMarginUnits<public> : float = 30.0
    TargetViewportAspect<public> : float = 16.0 / 9.0

    # Horizontal isolation spacing between instanced PF_BoardSlot rigs (100 m = 10000 cm).
    MaxBoardSlots<public> : int = 4
    SlotSpacingCm<public> : float = 10000.0

    # Orthographic camera distance behind the board plane along -Forward.
    CameraDistanceCm<public> : float = 500.0

    # Render sorting layers (smaller Forward is closer to a +Forward-facing camera).
    DepthBackdropCm<public> : float = 20.0
    DepthWallCm<public> : float = 10.0
    DepthBrickCm<public> : float = 0.0
    DepthPaddleCm<public> : float = -2.0
    DepthLootCm<public> : float = -4.0
    DepthBallCm<public> : float = -6.0
    DepthVfxCm<public> : float = -8.0

    # Simple 2D logical point helper.
    logical_point<public> := struct:
        X<public> : float = 0.0
        Y<public> : float = 0.0

    # Required orthographic projection width (in cm) to keep the full board height
    # plus vertical border margins unclipped on a 16:9 viewport with square pixels.
    # At 800x900 with 30-unit top/bottom margin -> H_total = 960 -> W_cam = 1706.67 cm.
    # (Center playfield = ~46.9% width, sidebars = ~26.6% each.)
    ComputeOrthoWidthCm<public>(ViewportAspect:float)<computes> : float =
        TotalVisibleHeightUnits := BoardHeight + (BoardVerticalMarginUnits * 2.0)
        TotalVisibleHeightUnits * ViewportAspect * CmPerLogicalUnit

    # Default orthographic projection width for 16:9.
    DefaultOrthoWidthCm<public>()<computes> : float =
        ComputeOrthoWidthCm(TargetViewportAspect)

    # Convert logical (X, Y) + layer depth (cm) to slot-local LUF vector3.
    LogicalToLocal<public>(LogicalX:float, LogicalY:float, LayerDepthCm:float)<transacts> : vector3 =
        vector3:
            Left := (BoardHalfWidth - LogicalX) * CmPerLogicalUnit
            Up := (BoardHalfHeight - LogicalY) * CmPerLogicalUnit
            Forward := LayerDepthCm

    # Convert logical_point + layer depth (cm) to slot-local LUF vector3.
    LogicalPointToLocal<public>(Point:logical_point, LayerDepthCm:float)<transacts> : vector3 =
        LogicalToLocal(Point.X, Point.Y, LayerDepthCm)

    # Convert slot-local LUF vector3 back to logical (X, Y).
    LocalToLogical<public>(LocalPos:vector3)<transacts> : logical_point =
        logical_point:
            X := BoardHalfWidth - (LocalPos.Left / CmPerLogicalUnit)
            Y := BoardHalfHeight - (LocalPos.Up / CmPerLogicalUnit)

    # Compute the world-space origin offset for a board slot index (0..3).
    SlotWorldOrigin<public>(SlotIndex:int)<transacts> : vector3 =
        vector3:
            Left := -(SlotIndex * 1.0) * SlotSpacingCm
            Up := 0.0
            Forward := 0.0

    # Compute paddle center X clamped strictly inside the left/right border walls.
    ClampPaddleX<public>(DesiredX:float, PaddleHalfWidth:float)<computes> : float =
        MinX := PaddleHalfWidth
        MaxX := BoardWidth - PaddleHalfWidth
        if (DesiredX < MinX):
            MinX
        else if (DesiredX > MaxX):
            MaxX
        else:
            DesiredX

    # Compute the logical center of a brick cell (Col: 0..11, Row: 0..9).
    BrickCellCenter<public>(Col:int, Row:int)<transacts> : logical_point =
        CellW := BrickGridWidth / (BrickCols * 1.0)
        CellH := BrickGridHeight / (BrickRows * 1.0)
        logical_point:
            X := BrickGridLeftX + ((Col * 1.0) + 0.5) * CellW
            Y := BrickGridTopY + ((Row * 1.0) + 0.5) * CellH

    # Lightweight self-check verifying corner round-trips stay within 0.01 logical units.
    RunRoundTripSelfCheck<public>(Tolerance:float)<transacts> : logic =
        TestPoints := array:
            logical_point{X := 0.0, Y := 0.0}
            logical_point{X := BoardWidth, Y := 0.0}
            logical_point{X := 0.0, Y := BoardHeight}
            logical_point{X := BoardWidth, Y := BoardHeight}
            logical_point{X := BoardHalfWidth, Y := PaddleBaselineY}
        var AllPass : logic = true
        for (Pt : TestPoints):
            RoundTrip := LocalToLogical(LogicalPointToLocal(Pt, DepthBrickCm))
            DX := Abs(RoundTrip.X - Pt.X)
            DY := Abs(RoundTrip.Y - Pt.Y)
            if (DX > Tolerance or DY > Tolerance):
                set AllPass = false
        AllPass
