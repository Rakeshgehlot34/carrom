/// Tunable gameplay, layout ratio, physics, and audio constants for Carrom.
///
/// All spatial geometry is expressed as ratios of [worldBoardSize] (or screen
/// `boardSize` in pixels) so rendering and physics scale uniformly across all
/// phone and tablet resolutions without hardcoded pixel coordinates.
class GameConstants {
  GameConstants._();

  // ---------------------------------------------------------------------------
  // World & Board Ratio Geometry
  // ---------------------------------------------------------------------------

  /// Logical square dimension of the entire Carrom board (including outer frame)
  /// in Forge2D world units (meters). Keeping bodies near 0.3–1.0 m puts them
  /// squarely in Forge2D's optimal solver range.
  static const double worldBoardSize = 10.0;
  static const double worldHalfBoard = worldBoardSize / 2.0;

  /// Outer wooden frame thickness ratio per side relative to boardSize.
  static const double frameWidthRatio = 0.068;

  /// Inner playable surface half-extent ratio relative to boardSize.
  static const double playableHalfRatio = 0.5 - frameWidthRatio; // 0.432

  /// Corner frame outer corner rounding ratio relative to boardSize.
  static const double frameCornerRadiusRatio = 0.042;

  /// Inner cushion corner rounding ratio relative to boardSize.
  static const double innerCornerRadiusRatio = 0.024;

  // ---------------------------------------------------------------------------
  // Piece & Pocket Ratios (relative to boardSize)
  // ---------------------------------------------------------------------------

  /// Radius of each Carrom coin (white, black, queen) as a ratio of boardSize.
  static const double coinRadiusRatio = 0.0325;

  /// Radius of the striker as a ratio of boardSize.
  static const double strikerRadiusRatio = 0.043;

  /// Radius of each corner pocket as a ratio of boardSize.
  static const double pocketRadiusRatio = 0.049;

  /// Small wood margin between pocket rim and inner cushion wall.
  static const double pocketWallInsetRatio = 0.006;

  /// Distance from board center to each pocket center along X and Y axes.
  static const double pocketCenterOffsetRatio =
      playableHalfRatio - pocketRadiusRatio - pocketWallInsetRatio; // 0.377

  /// Fallback radial capture fraction aligned with 60% Striker overlap.
  static const double pocketCaptureRatio = 0.72;

  /// Minimum circular area fraction (60%) of a coin or striker that must lie
  /// inside the black pocket pit before it drops completely into the goal.
  static const double pocketMinEnterFraction = 0.60;

  /// Deep pit fraction above which pieces always capture regardless of speed.
  static const double pocketDeepEnterFraction = 0.78;

  /// Speed threshold (m/s) above which an outward-moving 60%..78% rim skim
  /// continues past the lip instead of dropping in.
  static const double pocketFastRimOutSpeed = 8.5;

  // ---------------------------------------------------------------------------
  // Board Markings Ratios (relative to boardSize)
  // ---------------------------------------------------------------------------

  /// Distance from board center to each player's baseline center Y.
  static const double baselineYOffsetRatio = 0.312;

  /// Horizontal half-span of the baseline between the two end circles.
  static const double baselineHalfLengthRatio = 0.245;

  /// Half-thickness of the dual-line baseline band.
  static const double baselineBandHalfRatio = 0.017;

  /// Radius of the red/gold circles at each end of a baseline.
  static const double baselineEndCircleRatio = 0.023;

  /// Center inner circle radius (holds the Queen).
  static const double centerInnerCircleRatio = 0.036;

  /// Center outer break circle radius (surrounds the 19-coin rack).
  static const double centerOuterCircleRatio = 0.172;

  /// Diagonal corner arrow start & end ratios from center.
  static const double cornerArrowStartRatio = 0.155;
  static const double cornerArrowEndRatio = 0.295;
  static const double cornerArrowArcRadiusRatio = 0.048;

  // ---------------------------------------------------------------------------
  // World-space Derived Dimensions (meters)
  // ---------------------------------------------------------------------------

  static const double playableHalfWorld = playableHalfRatio * worldBoardSize;
  static const double coinRadiusWorld = coinRadiusRatio * worldBoardSize;
  static const double strikerRadiusWorld = strikerRadiusRatio * worldBoardSize;
  static const double pocketRadiusWorld = pocketRadiusRatio * worldBoardSize;
  static const double pocketCenterOffsetWorld =
      pocketCenterOffsetRatio * worldBoardSize;
  static const double pocketCaptureDistanceWorld =
      pocketRadiusWorld * pocketCaptureRatio;
  static const double baselineYOffsetWorld =
      baselineYOffsetRatio * worldBoardSize;
  static const double baselineHalfLengthWorld =
      baselineHalfLengthRatio * worldBoardSize;

  // ---------------------------------------------------------------------------
  // Physics Tuning (Forge2D)
  // ---------------------------------------------------------------------------

  /// Fixed physics simulation step (60 Hz).
  static const double fixedTimeStep = 1.0 / 60.0;

  /// Solver sub-steps per fixed step for crisp high-speed collisions.
  static const int physicsSubSteps = 4;

  /// Coin-to-coin and coin-to-surface restitution (bounciness).
  static const double coinRestitution = 0.72;

  /// Striker restitution for lively breaks and rebounds.
  static const double strikerRestitution = 0.80;

  /// Wooden cushion wall restitution.
  static const double wallRestitution = 0.75;

  /// Disc-to-disc Coulomb friction (low for clean cut shots).
  static const double pieceFriction = 0.08;

  /// Wall Coulomb friction.
  static const double wallFriction = 0.12;

  /// Linear damping simulating board powder friction (recommended 1.8 - 2.5).
  static const double boardLinearDamping = 2.05;

  /// Angular damping to settle coin spin naturally.
  static const double pieceAngularDamping = 3.2;

  /// Relative densities (striker is heavier than coins for proper break momentum).
  static const double coinDensity = 1.0;
  static const double strikerDensity = 2.3;

  // ---------------------------------------------------------------------------
  // Shot & Input Tuning (world units / ratios)
  // ---------------------------------------------------------------------------

  /// Minimum pull distance beyond which aiming engages from the striker.
  static const double aimEngageDistanceWorld = 0.24;

  /// Dragging back within this radius of the striker cancels the shot.
  static const double cancelAimRadiusWorld = 0.28;

  /// Pull distance in world units corresponding to 100% shot power.
  static const double maxPullDistanceWorld = 2.15;

  /// Touch hit radius multiplier around the striker for grabbing/aiming.
  static const double strikerTouchRadiusWorld = strikerRadiusWorld * 2.1;

  /// Vertical tolerance around the active baseline to detect baseline sliding.
  static const double baselineTouchBandWorld = strikerRadiusWorld * 2.1;

  /// Nonlinear power curve exponent (>1 gives fine precision at low power).
  static const double powerCurveExponent = 1.65;

  /// Minimum shot speed (m/s) when shooting just outside the cancel radius.
  static const double minShotSpeed = 2.8;

  /// Maximum capped shot speed (m/s) at full pull.
  static const double maxShotSpeed = 31.0;

  // ---------------------------------------------------------------------------
  // Rest Detection
  // ---------------------------------------------------------------------------

  /// Linear speed threshold (m/s) below which pieces are considered at rest.
  static const double restLinearSpeedThreshold = 0.08;

  /// Angular speed threshold (rad/s) below which spin is considered at rest.
  static const double restAngularSpeedThreshold = 0.20;

  /// Minimum time after shot release before rest detection can conclude a turn.
  static const double minShotActiveSeconds = 0.16;

  /// Failsafe max duration of a single shot to prevent indefinite creep.
  static const double maxShotActiveSeconds = 12.0;

  // ---------------------------------------------------------------------------
  // Standard Carrom Rules & Scoring Table
  // ---------------------------------------------------------------------------

  static const int totalWhiteCoins = 9;
  static const int totalBlackCoins = 9;
  static const int whiteCoinPoints = 20;
  static const int blackCoinPoints = 10;
  static const int queenPoints = 50;

  /// Classic Black & White ruleset scoring table.
  static const int classicCoinPoints = 1;
  static const int classicQueenPoints = 3;
  static const int classicFoulFlatPenalty = 1;

  /// Rounds required to clinch a Best-of-3 series.
  static const int bestOfThreeRoundsToWin = 2;

  /// Flat penalty deducted on foul when the player has no pocketed own coin.
  static const int foulFlatPenalty = 10;

  /// Minimum allowed player score (scores never drop below zero).
  static const int minScore = 0;

  /// Margins used when placing returned coins and checking off-board bodies.
  static const double returnSpiralAngleStepRad = 0.55;
  static const double returnSpiralRadialStepWorld = coinRadiusWorld * 0.28;
  static const double returnSpiralMaxRadiusWorld = playableHalfWorld * 0.72;
  static const double returnClearanceMarginWorld = 0.02;
  static const double boardOutOfBoundsMarginWorld = 0.15;

  // ---------------------------------------------------------------------------
  // Default Settings & Player Names
  // ---------------------------------------------------------------------------

  static const String defaultPlayer1Name = 'Player 1';
  static const String defaultPlayer2Name = 'Player 2';
  static const String defaultTeam1PartnerName = 'Player 3';
  static const String defaultTeam2Player1Name = 'Player 2';
  static const String defaultTeam2Player2Name = 'Player 4';
  static const String computerPlayerName = 'Computer';
  static const int maxPlayerNameLength = 12;

  static const double computerSlideDurationSeconds = 0.55;
  static const double computerAimDurationSeconds = 0.55;

  /// Easy CPU imperfection envelopes around the nominal geometric shot.
  static const double easyAiAngleJitterRad = 0.085;
  static const double easyAiPowerJitter = 0.14;

  static const bool defaultSoundEnabled = true;
  static const bool defaultVibrationEnabled = true;
  static const bool defaultTimerEnabled = true;
  static const bool defaultShowAimGuide = true;
  static const double defaultShotSensitivity = 1.0;
  static const double minShotSensitivity = 0.6;
  static const double maxShotSensitivity = 1.6;

  // ---------------------------------------------------------------------------
  // App Logo & Extensible Trophy Stage Milestones
  // ---------------------------------------------------------------------------

  static const String appLogoAsset = 'assets/images/app_logo.png';

  static const int defaultProfileWinsRequired = 0;
  static const int trophyStage1WinsRequired = 1;
  static const int trophyStage2WinsRequired = 3;
  static const int trophyStage3WinsRequired = 5;
  static const int trophyStage4WinsRequired = 10;
  static const int trophyStage5WinsRequired = 25;
  static const int trophyStage6WinsRequired = 50;
  static const int trophyStage7WinsRequired = 100;

  // Skill & Mode Milestone Targets
  static const int queenCoversMilestoneTarget = 3;
  static const int computerWinsMilestoneTarget = 3;
  static const int teamWinsMilestoneTarget = 3;
  static const int cleanWinsMilestoneTarget = 3;
  static const int winStreakMilestoneTarget = 3;

  // ---------------------------------------------------------------------------
  // Audio Assets (relative to assets/audio/)
  // ---------------------------------------------------------------------------

  static const String sfxStrikerHit = 'striker_hit.wav';
  static const String sfxCoinHit = 'coin_hit.wav';
  static const String sfxWallHit = 'wall_hit.wav';
  static const String sfxPocketDrop = 'pocket_drop.wav';
  static const String sfxWin = 'win.wav';
  static const String sfxFoul = 'foul.wav';
  static const String sfxQueenCover = 'queen_cover.wav';

  /// Minimum relative approach speed to trigger a collision click sound.
  static const double minAudioHitSpeed = 0.7;

  /// Minimum milliseconds between consecutive collision sounds to avoid spam.
  static const int minCollisionAudioGapMs = 55;

  /// Minimum milliseconds between consecutive collision haptics to avoid IPC jank.
  static const int minCollisionHapticGapMs = 95;

  // ---------------------------------------------------------------------------
  // Turn Timer, HUD Panels & Animations
  // ---------------------------------------------------------------------------

  /// Seconds allotted per shot before the turn automatically switches.
  static const double turnTimeSeconds = 30.0;

  /// Largest slice of the shot clock one frame may consume.
  ///
  /// A resume-from-background frame can report several seconds of `dt`.
  /// Capping the step keeps that hitch from skipping the rest of the turn.
  static const double maxTurnTimerStepSeconds = 1.0;

  /// Remaining seconds threshold where the countdown ring turns orange.
  static const int lowTimeThreshold = 10;

  /// Remaining seconds threshold where the countdown turns red, pulses, and ticks haptics.
  static const int criticalTimeThreshold = 5;

  /// Consecutive timeouts by the same player that triggers a foul penalty.
  static const int timeoutFoulAfter = 3;

  /// Panel visual emphasis for active vs inactive player.
  static const double activePanelOpacity = 1.0;
  static const double inactivePanelOpacity = 0.55;
  static const double activePanelScale = 1.05;

  /// Animation durations (milliseconds).
  static const int turnTransitionDurationMs = 300;
  static const int turnBannerDurationMs = 1200;
  static const int turnBannerFadeDurationMs = 300;
  static const int scoreCountDurationMs = 280;

  /// Duration of the coin/striker pocket suction & fade animation (seconds).
  static const double pocketDropAnimSeconds = 0.16;

  /// Duration of floating score/foul text popups rising over a pocket (seconds).
  static const double floatingPopupDurationSeconds = 0.78;

  /// Bottom-edge comfort: fraction of board bottom edge triggering extra pull assist.
  static const double edgeAimBoostZoneRatio = 0.22;

  /// Extra world-unit pull boost granted when dragging near the tight bottom edge.
  static const double edgeAimMaxPullBonusWorld = 0.95;

  /// Default opt-in setting for bottom-edge aim comfort & side fine-power slider.
  static const bool defaultCompactEdgeAimAssist = true;

  /// Minimum readable font size across HUD labels (sp).
  static const double minHudTextSize = 14.0;

  // ---------------------------------------------------------------------------
  // Home Screen & Menu Ergonomics (4/8/12/16/24 spacing scale, Phase 2)
  // ---------------------------------------------------------------------------

  static const String appVersionLabel = 'Carrom v1.1.0+2';

  static const double space4 = 4.0;
  static const double space8 = 8.0;
  static const double space12 = 12.0;
  static const double space16 = 16.0;
  static const double space24 = 24.0;

  static const double minTouchTargetDp = 48.0;
  static const double menuIconSizeDp = 24.0;
  static const double menuButtonRadiusDp = 16.0;
  static const double menuPrimaryButtonHeightDp = 62.0;
  static const double menuSecondaryButtonHeightDp = 56.0;
  static const double menuSmallButtonHeightDp = 52.0;
  static const double homeMaxContentWidthDp = 420.0;

  static const double menuPressScale = 0.96;
  static const int menuPressDurationMs = 100;
  static const int homeBgDriftSeconds = 18;
  static const int homeLogoPulseMs = 2400;

  /// Feature flag controlling whether the "User Profile & Trophies" option is
  /// shown inside the Home profile popover.
  static const bool showProfileOptionInPopover = true;

  /// Maximum completed matches retained in local profile history.
  static const int maxMatchHistoryEntries = 10;
}

