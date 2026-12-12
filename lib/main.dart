import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Kunci orientasi menjadi tampilan landscape di Android
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const PetualanganCeriaApp());
}

class PetualanganCeriaApp extends StatelessWidget {
  const PetualanganCeriaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Petualangan Ceria',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
      ),
      home: const GameScreen(),
    );
  }
}

// ============================================================================
// MODEL DATA & KONFIGURASI PERMAINAN
// ============================================================================
enum Difficulty { easy, medium, hard }

enum GameState { menu, playing, paused, levelClear, victory, gameOver }

class DifficultyConfig {
  final int lives;
  final double enemySpeedMult;
  final double bossHpMult;
  final double bossSpeedMult;
  final double bossFireInterval;

  const DifficultyConfig({
    required this.lives,
    required this.enemySpeedMult,
    required this.bossHpMult,
    required this.bossSpeedMult,
    required this.bossFireInterval,
  });
}

const Map<Difficulty, DifficultyConfig> difficultySettings = {
  Difficulty.easy: DifficultyConfig(
    lives: 6,
    enemySpeedMult: 0.8,
    bossHpMult: 0.75,
    bossSpeedMult: 0.8,
    bossFireInterval: 2.5,
  ),
  Difficulty.medium: DifficultyConfig(
    lives: 4,
    enemySpeedMult: 1.0,
    bossHpMult: 1.0,
    bossSpeedMult: 1.0,
    bossFireInterval: 1.9,
  ),
  Difficulty.hard: DifficultyConfig(
    lives: 3,
    enemySpeedMult: 1.3,
    bossHpMult: 1.4,
    bossSpeedMult: 1.3,
    bossFireInterval: 1.35,
  ),
};

class WorldTheme {
  final String name;
  final String icon;
  final Color skyTop;
  final Color skyBottom;
  final Color hillColor;

  const WorldTheme({
    required this.name,
    required this.icon,
    required this.skyTop,
    required this.skyBottom,
    required this.hillColor,
  });
}

const List<WorldTheme> worldThemes = [
  WorldTheme(
    name: 'Lembah Ceria',
    icon: '🌿',
    skyTop: Color(0xFF38BDF8),
    skyBottom: Color(0xFFBAE6FD),
    hillColor: Color(0xFF4ADE80),
  ),
  WorldTheme(
    name: 'Hutan Lumut',
    icon: '🍄',
    skyTop: Color(0xFF0284C7),
    skyBottom: Color(0xFFA7F3D0),
    hillColor: Color(0xFF16A34A),
  ),
  WorldTheme(
    name: 'Ngarai Senja',
    icon: '🏜️',
    skyTop: Color(0xFF0369A1),
    skyBottom: Color(0xFFFDE68A),
    hillColor: Color(0xFF65A30D),
  ),
  WorldTheme(
    name: 'Gunung Api',
    icon: '🌋',
    skyTop: Color(0xFF312E81),
    skyBottom: Color(0xFFFB923C),
    hillColor: Color(0xFF991B1B),
  ),
  WorldTheme(
    name: 'Kastil Naga',
    icon: '🏰',
    skyTop: Color(0xFF0F172A),
    skyBottom: Color(0xFFDC2626),
    hillColor: Color(0xFF7F1D1D),
  ),
];

class MissionReq {
  final String type;
  final String icon;
  final int req;

  const MissionReq(this.type, this.icon, this.req);
}

class LevelConfig {
  final int num;
  final double width;
  final double gateX;
  final WorldTheme theme;
  final String bossType;
  final String bossIcon;
  final bool isFinalBoss;
  final List<MissionReq> mission;

  LevelConfig({
    required this.num,
    required this.width,
    required this.gateX,
    required this.theme,
    required this.bossType,
    required this.bossIcon,
    required this.isFinalBoss,
    required this.mission,
  });
}

class SolidBlock {
  final String type; // tanah, platform, langit_gua, kotak
  double x, y, w, h;
  final String? drop;

  SolidBlock({
    required this.type,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.drop,
  });

  Rect get rect => Rect.fromLTWH(x, y, w, h);
}

class HazardBlock {
  final String type; // jebakan, api, batu
  double x, y, w, h;

  HazardBlock({
    required this.type,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
  });

  Rect get rect => Rect.fromLTWH(x + 4, y + 4, w - 8, h - 4);
}

class GameItem {
  final String type; // koin, nyawa, bintang, permata, kunci, jamur, senjata_api, perisai
  double x, y, w, h;

  GameItem({
    required this.type,
    required this.x,
    required this.y,
    this.w = 30,
    this.h = 30,
  });

  Rect get rect => Rect.fromLTWH(x, y, w, h);
}

class Enemy {
  final String type;
  final bool isFinalBoss;
  double x, y, w, h;
  double vx;
  final double minX, maxX;
  final double baseY;
  int hp;
  final int maxHp;
  int facing;
  double hitFlash;
  double actionTimer;

  Enemy({
    required this.type,
    this.isFinalBoss = false,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.vx,
    required this.minX,
    required this.maxX,
    this.baseY = 0,
    required this.hp,
    int? maxHp,
    this.facing = -1,
    this.hitFlash = 0,
    this.actionTimer = 1.5,
  }) : maxHp = maxHp ?? hp;

  Rect get rect => Rect.fromLTWH(x, y, w, h);
}

class Projectile {
  String owner; // player, boss
  double x, y, w, h;
  double vx, vy;
  double life;
  int dmg;

  Projectile({
    required this.owner,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    required this.vx,
    required this.vy,
    required this.life,
    this.dmg = 1,
  });

  Rect get rect => Rect.fromLTWH(x, y, w, h);
}

class Particle {
  double x, y, vx, vy, r, life, maxLife;
  Color color;

  Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.r,
    required this.color,
    required this.life,
    required this.maxLife,
  });
}

class WorldZone {
  final List<SolidBlock> solids = [];
  final List<HazardBlock> hazards = [];
  final List<GameItem> items = [];
  final List<Enemy> enemies = [];
  final double width;
  final bool isUnderground;
  final Rect? exitPortal;
  final double surfaceReturnX;

  WorldZone({
    required this.width,
    required this.isUnderground,
    this.exitPortal,
    this.surfaceReturnX = 0,
  });
}

class Player {
  double x = 70;
  double y = 340;
  double w = 38;
  double h = 56;
  final double standH = 56;
  final double crouchH = 34;
  bool isCrouching = false;
  double vx = 0;
  double vy = 0;
  int facing = 1;
  bool onGround = false;
  int jumpsLeft = 2;
  String state = 'diam';
  double animTime = 0;
  int lives = 6;
  int maxLives = 6;
  bool isSuper = false;
  int weaponLevel = 1;
  int shieldCharges = 0;
  double shieldActiveTimer = 0;
  double invulnTimer = 0;
  double attackTimer = 0;
  final double attackDuration = 0.24;
  final Set<Enemy> attackHitSet = {};
  double shootCooldown = 0;
  double shootFlashTimer = 0;
  double landDustTimer = 0;
  double portalCooldown = 0;

  Rect get rect => Rect.fromLTWH(x, y, w, h);
}

// ============================================================================
// LAYAR UTAMA GAME & LOGIKA ENGINE 60 FPS
// ============================================================================
class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  static const int totalLevels = 50;
  static const double worldViewH = 540.0;

  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  double _globalTime = 0;
  double _screenShake = 0;
  double _cameraX = 0;
  double _viewW = 960;
  double _viewH = worldViewH;

  GameState _gameState = GameState.menu;
  Difficulty _difficulty = Difficulty.easy;
  int _unlockedMaxLevel = 1;
  int _selectedMenuLevel = 1;
  int _currentLevelNum = 1;
  bool _muted = false;

  late LevelConfig _lvlCfg;
  late WorldZone _surfaceZone;
  late WorldZone _undergroundZone;
  late WorldZone _activeZone;

  late Rect _portalInRect;
  late Rect _checkpointRect;
  bool _checkpointActivated = false;
  late Rect _bossGateRect;
  bool _bossGateUnlocked = false;

  final Player _player = Player();
  final Map<String, int> _missionProgress = {};
  final List<Projectile> _projectiles = [];
  final List<Particle> _particles = [];
  final math.Random _rng = math.Random();

  // Status Input Stik Virtual
  bool _keyLeft = false;
  bool _keyRight = false;
  bool _keyDown = false;
  bool _jumpPressed = false;
  bool _attackPressed = false;
  bool _shootPressed = false;
  bool _shieldPressed = false;

  @override
  void initState() {
    super.initState();
    _loadLevel(1, keepGear: false);
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _playSfx() {
    if (!_muted) {
      SystemSound.play(SystemSoundType.click);
    }
  }

  LevelConfig _buildLevelConfig(int levelNum) {
    final themeIdx = math.min(4, (levelNum - 1) ~/ 10);
    final theme = worldThemes[themeIdx];
    final isFinalBoss = levelNum == totalLevels;
    final double gateX = 5600.0 + levelNum * 55.0;
    final double arenaW = isFinalBoss ? 1150.0 : 960.0;
    final double width = gateX + arenaW;

    String bossType = 'boss_slime';
    String bossIcon = '👑';
    if (isFinalBoss) {
      bossType = 'boss_naga';
      bossIcon = '🐲';
    } else if (levelNum % 5 == 0 || levelNum > 40) {
      bossType = 'boss_naga';
      bossIcon = '🐉';
    } else if (levelNum % 3 == 0 || levelNum > 25) {
      bossType = 'boss_orc';
      bossIcon = '👹';
    }

    final int koinReq = 12 + (levelNum * 0.45).floor();
    final String gemType = levelNum % 2 == 1 ? 'permata' : 'bintang';
    final String gemIcon = levelNum % 2 == 1 ? '💎' : '⭐';
    final int gemReq = 2 + (levelNum ~/ 15);

    return LevelConfig(
      num: levelNum,
      width: width,
      gateX: gateX,
      theme: theme,
      bossType: bossType,
      bossIcon: bossIcon,
      isFinalBoss: isFinalBoss,
      mission: [
        MissionReq('koin', '🪙', koinReq),
        MissionReq(gemType, gemIcon, gemReq),
        const MissionReq('kunci', '🔑', 1),
      ],
    );
  }

  void _loadLevel(int levelNum, {required bool keepGear}) {
    _currentLevelNum = levelNum.clamp(1, totalLevels);
    _lvlCfg = _buildLevelConfig(_currentLevelNum);
    final diff = difficultySettings[_difficulty]!;
    final spd = diff.enemySpeedMult * (1 + _lvlCfg.num * 0.008);
    final gemType = _lvlCfg.mission[1].type;

    _surfaceZone = WorldZone(width: _lvlCfg.width, isUnderground: false);
    final double portalInX = (_lvlCfg.gateX * 0.34).floorToDouble();
    final double portalOutSurfaceX = (_lvlCfg.gateX * 0.66).floorToDouble();
    final double checkpointX = (_lvlCfg.gateX * 0.52).floorToDouble();

    _portalInRect = Rect.fromLTWH(portalInX, 404, 68, 56);
    _checkpointRect = Rect.fromLTWH(checkpointX, 392, 48, 68);
    _checkpointActivated = false;
    _bossGateRect = Rect.fromLTWH(_lvlCfg.gateX, 340, 92, 120);
    _bossGateUnlocked = false;

    double curX = 0;
    int segIndex = 0;
    while (curX < _lvlCfg.width) {
      final remaining = _lvlCfg.width - curX;
      final nearGateOrArena = curX >= _lvlCfg.gateX - 350;
      final nearPortal = (curX - portalInX).abs() < 260 ||
          (curX - portalOutSurfaceX).abs() < 260;

      final double segLen = nearGateOrArena
          ? remaining
          : math.min(remaining, 640.0 + ((segIndex * 193) % 380));

      for (double tx = curX; tx < curX + segLen; tx += 64) {
        _surfaceZone.solids
            .add(SolidBlock(type: 'tanah', x: tx, y: 460, w: 64, h: 80));
      }

      if (!nearGateOrArena && segLen >= 420) {
        final double midX = curX + (segLen * 0.45).floorToDouble();
        final int pattern = (_lvlCfg.num + segIndex) % 4;

        if (pattern == 0) {
          _surfaceZone.solids.add(SolidBlock(
              type: 'platform', x: midX - 110, y: 345, w: 130, h: 26));
          _surfaceZone.solids.add(SolidBlock(
              type: 'kotak',
              x: midX - 67,
              y: 301,
              w: 44,
              h: 44,
              drop: segIndex % 2 == 0 ? 'senjata_api' : 'perisai'));
          _surfaceZone.solids.add(SolidBlock(
              type: 'platform', x: midX + 70, y: 260, w: 130, h: 26));
          _surfaceZone.items
              .add(GameItem(type: gemType, x: midX + 120, y: 215));
        } else if (pattern == 1) {
          // Lorong merunduk
          _surfaceZone.solids.add(SolidBlock(
              type: 'langit_gua', x: midX - 70, y: 310, w: 180, h: 102));
          _surfaceZone.items
              .add(GameItem(type: 'koin', x: midX - 30, y: 424, w: 28, h: 28));
          _surfaceZone.items
              .add(GameItem(type: 'koin', x: midX + 15, y: 424, w: 28, h: 28));
          _surfaceZone.items
              .add(GameItem(type: 'koin', x: midX + 60, y: 424, w: 28, h: 28));
        } else if (pattern == 2) {
          if (!nearPortal) {
            _surfaceZone.hazards.add(HazardBlock(
                type: segIndex % 2 == 0 ? 'jebakan' : 'api',
                x: midX,
                y: 432,
                w: 46,
                h: 28));
          }
          _surfaceZone.solids.add(SolidBlock(
              type: 'platform', x: midX - 30, y: 325, w: 140, h: 26));
          _surfaceZone.solids.add(SolidBlock(
              type: 'kotak',
              x: midX + 18,
              y: 281,
              w: 44,
              h: 44,
              drop: segIndex % 3 == 0 ? 'jamur' : 'koin'));
        } else {
          _surfaceZone.solids.add(SolidBlock(
              type: 'kotak',
              x: midX - 44,
              y: 416,
              w: 44,
              h: 44,
              drop: 'koin'));
          _surfaceZone.solids.add(SolidBlock(
              type: 'kotak',
              x: midX,
              y: 416,
              w: 44,
              h: 44,
              drop: 'perisai'));
          _surfaceZone.items
              .add(GameItem(type: 'koin', x: midX - 90, y: 416, w: 28, h: 28));
          _surfaceZone.items
              .add(GameItem(type: 'koin', x: midX + 60, y: 416, w: 28, h: 28));
        }

        if (!nearPortal) {
          final int enemyRoll = (_lvlCfg.num + segIndex) % 5;
          final double eMin = curX + 60;
          final double eMax = curX + segLen - 80;
          if (enemyRoll == 0) {
            _surfaceZone.enemies.add(Enemy(
                type: 'slime',
                x: midX + 80,
                y: 424,
                w: 38,
                h: 36,
                vx: -1.6 * spd,
                minX: eMin,
                maxX: eMax,
                hp: 1));
          } else if (enemyRoll == 1) {
            _surfaceZone.enemies.add(Enemy(
                type: 'kurakura',
                x: midX + 80,
                y: 420,
                w: 42,
                h: 40,
                vx: -1.5 * spd,
                minX: eMin,
                maxX: eMax,
                hp: 2));
          } else if (enemyRoll == 2) {
            _surfaceZone.enemies.add(Enemy(
                type: 'kepiting',
                x: midX + 80,
                y: 424,
                w: 42,
                h: 36,
                vx: 2.1 * spd,
                minX: eMin,
                maxX: eMax,
                hp: 2,
                facing: 1));
          } else if (enemyRoll == 3) {
            _surfaceZone.enemies.add(Enemy(
                type: 'kelelawar',
                x: midX + 80,
                y: 375,
                w: 42,
                h: 32,
                vx: -2.2 * spd,
                minX: eMin,
                maxX: eMax,
                baseY: 375,
                hp: 1));
          } else {
            _surfaceZone.enemies.add(Enemy(
                type: 'monster',
                x: midX + 80,
                y: 396,
                w: 46,
                h: 64,
                vx: -1.6 * spd,
                minX: eMin,
                maxX: eMax,
                hp: 3));
          }
        }
      }

      curX += segLen;
      if (!nearGateOrArena && curX < _lvlCfg.width) {
        final double gapW = 115.0 + (segIndex % 2) * 25.0;
        _surfaceZone.solids.add(SolidBlock(
            type: 'platform', x: curX + 12, y: 375, w: gapW - 24, h: 24));
        curX += gapW;
      }
      segIndex++;
    }

    // Platform Arena Boss
    final double arenaStart = _lvlCfg.gateX + 160;
    _surfaceZone.solids.add(
        SolidBlock(type: 'platform', x: arenaStart + 80, y: 340, w: 150, h: 26));
    _surfaceZone.solids.add(SolidBlock(
        type: 'platform', x: arenaStart + 360, y: 265, w: 160, h: 26));
    _surfaceZone.solids.add(SolidBlock(
        type: 'platform', x: arenaStart + 650, y: 340, w: 150, h: 26));

    // Boss Level
    final int baseBossHp = 12 +
        (_lvlCfg.num * 0.75).floor() +
        (_lvlCfg.isFinalBoss ? 25 : 0);
    final int bossHp = (baseBossHp * diff.bossHpMult).round();
    double bossW = 94, bossH = 94;
    if (_lvlCfg.bossType == 'boss_orc') {
      bossW = 84;
      bossH = 118;
    } else if (_lvlCfg.bossType == 'boss_naga') {
      bossW = _lvlCfg.isFinalBoss ? 134 : 110;
      bossH = _lvlCfg.isFinalBoss ? 156 : 130;
    }

    _surfaceZone.enemies.add(Enemy(
      type: _lvlCfg.bossType,
      isFinalBoss: _lvlCfg.isFinalBoss,
      x: _lvlCfg.width - 240,
      y: 460 - bossH,
      w: bossW,
      h: bossH,
      vx: -(2.2 + _lvlCfg.num * 0.025) * diff.bossSpeedMult,
      minX: _lvlCfg.gateX + 120,
      maxX: _lvlCfg.width - 150,
      hp: bossHp,
    ));

    // Dunia Bawah Tanah (Underground Sub-World)
    const double ugWidth = 2300.0;
    _undergroundZone = WorldZone(
      width: ugWidth,
      isUnderground: true,
      exitPortal: const Rect.fromLTWH(ugWidth - 190, 120, 68, 90),
      surfaceReturnX: portalOutSurfaceX + 18,
    );

    for (double x = 0; x < ugWidth; x += 64) {
      _undergroundZone.solids
          .add(SolidBlock(type: 'tanah', x: x, y: 460, w: 64, h: 80));
      _undergroundZone.solids
          .add(SolidBlock(type: 'langit_gua', x: x, y: 0, w: 64, h: 48));
    }

    _undergroundZone.solids.add(
        SolidBlock(type: 'langit_gua', x: 340, y: 48, w: 260, h: 364));
    for (double kx = 365; kx <= 560; kx += 45) {
      _undergroundZone.items
          .add(GameItem(type: 'koin', x: kx, y: 424, w: 28, h: 28));
    }

    _undergroundZone.solids
        .add(SolidBlock(type: 'platform', x: 740, y: 345, w: 160, h: 26));
    _undergroundZone.solids.add(SolidBlock(
        type: 'kotak', x: 798, y: 301, w: 44, h: 44, drop: 'senjata_api'));

    _undergroundZone.solids
        .add(SolidBlock(type: 'platform', x: 1000, y: 255, w: 180, h: 26));
    _undergroundZone.solids.add(SolidBlock(
        type: 'kotak', x: 1068, y: 211, w: 44, h: 44, drop: 'kunci'));
    _undergroundZone.items.add(GameItem(type: gemType, x: 1015, y: 210));
    _undergroundZone.items
        .add(GameItem(type: 'nyawa', x: 1135, y: 210, w: 28, h: 28));

    _undergroundZone.solids.add(
        SolidBlock(type: 'langit_gua', x: 1320, y: 48, w: 240, h: 364));
    for (double kx = 1345; kx <= 1520; kx += 45) {
      _undergroundZone.items
          .add(GameItem(type: 'koin', x: kx, y: 424, w: 28, h: 28));
    }

    _undergroundZone.solids
        .add(SolidBlock(type: 'platform', x: 1680, y: 335, w: 160, h: 26));
    _undergroundZone.solids.add(SolidBlock(
        type: 'kotak', x: 1738, y: 291, w: 44, h: 44, drop: 'perisai'));

    _undergroundZone.enemies.add(Enemy(
        type: 'kelelawar',
        x: 860,
        y: 390,
        w: 42,
        h: 32,
        vx: -2.3 * spd,
        minX: 660,
        maxX: 1180,
        baseY: 390,
        hp: 2));
    _undergroundZone.enemies.add(Enemy(
        type: 'slime',
        x: 1740,
        y: 424,
        w: 38,
        h: 36,
        vx: -1.8 * spd,
        minX: 1600,
        maxX: 1960,
        hp: 2));

    _activeZone = _surfaceZone;
    _missionProgress.clear();
    for (final m in _lvlCfg.mission) {
      _missionProgress[m.type] = 0;
    }

    _projectiles.clear();
    _particles.clear();
    _cameraX = 0;

    // Reset atau pertahankan perlengkapan pemain
    final prevLives = keepGear ? math.max(diff.lives, _player.lives) : diff.lives;
    final prevWeapon = keepGear ? _player.weaponLevel : 1;
    final prevShield = keepGear ? _player.shieldCharges : 0;
    final prevSuper = keepGear ? _player.isSuper : false;

    _player
      ..x = 70
      ..y = 340
      ..h = _player.standH
      ..isCrouching = false
      ..vx = 0
      ..vy = 0
      ..facing = 1
      ..onGround = false
      ..jumpsLeft = 2
      ..state = 'diam'
      ..lives = prevLives
      ..maxLives = diff.lives
      ..isSuper = prevSuper
      ..weaponLevel = prevWeapon
      ..shieldCharges = prevShield
      ..shieldActiveTimer = 0
      ..invulnTimer = 0
      ..attackTimer = 0
      ..shootCooldown = 0
      ..shootFlashTimer = 0
      ..portalCooldown = 0;
  }

  void _spawnParticles(
      double x, double y, Color color, int count, double speed) {
    for (int i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * math.pi * 2;
      final spd = (0.4 + _rng.nextDouble() * 0.8) * speed;
      _particles.add(Particle(
        x: x,
        y: y,
        vx: math.cos(angle) * spd,
        vy: math.sin(angle) * spd - 1.2,
        r: 2.5 + _rng.nextDouble() * 3.0,
        color: color,
        life: 0.35 + _rng.nextDouble() * 0.3,
        maxLife: 0.65,
      ));
    }
  }

  void _checkMissionComplete() {
    final allDone = _lvlCfg.mission
        .every((m) => (_missionProgress[m.type] ?? 0) >= m.req);
    if (allDone && !_bossGateUnlocked) {
      _bossGateUnlocked = true;
      _playSfx();
      if (!_activeZone.isUnderground) {
        _spawnParticles(_bossGateRect.center.dx, _bossGateRect.center.dy,
            const Color(0xFF4ADE80), 22, 4.5);
      }
    }
  }

  void _switchWorldZone(bool toUnderground) {
    _player.portalCooldown = 0.7;
    _projectiles.clear();
    _particles.clear();
    _playSfx();

    if (toUnderground) {
      _activeZone = _undergroundZone;
      _player.x = 90;
      _player.y = 350;
      _player.vx = 0;
      _player.vy = 0;
      _cameraX = 0;
      _spawnParticles(_player.x + 19, _player.y + 28,
          const Color(0xFF38BDF8), 18, 4.0);
    } else {
      _activeZone = _surfaceZone;
      _player.x = _undergroundZone.surfaceReturnX;
      _player.y = 320;
      _player.vx = 0;
      _player.vy = -6;
      _cameraX = math.max(0, _player.x - _viewW * 0.32);
      _spawnParticles(_player.x + 19, _player.y + 28,
          const Color(0xFF4ADE80), 18, 4.0);
    }
  }

  void _breakCrate(int idx) {
    final crate = _activeZone.solids[idx];
    _playSfx();
    _spawnParticles(crate.x + 22, crate.y + 22,
        const Color(0xFFD97706), 12, 3.8);
    _activeZone.items.add(GameItem(
      type: crate.drop ?? 'koin',
      x: crate.x + 7,
      y: crate.y + 6,
    ));
    _activeZone.solids.removeAt(idx);
  }

  void _damageEnemy(int idx, int dmg) {
    final e = _activeZone.enemies[idx];
    e.hp -= dmg;
    e.hitFlash = 0.15;
    _screenShake = 5;

    if (e.hp <= 0) {
      _playSfx();
      _spawnParticles(e.rect.center.dx, e.rect.center.dy,
          const Color(0xFFA3E635), 16, 4.2);
      final isBoss = e.type.startsWith('boss_');
      _activeZone.enemies.removeAt(idx);

      if (isBoss) {
        _player.state = 'victory';
        if (_currentLevelNum < totalLevels) {
          final nextLvl = _currentLevelNum + 1;
          if (nextLvl > _unlockedMaxLevel) {
            _unlockedMaxLevel = nextLvl;
          }
          _gameState = GameState.levelClear;
          Future.delayed(const Duration(milliseconds: 1400), () {
            if (!mounted) return;
            setState(() {
              _loadLevel(nextLvl, keepGear: true);
              _gameState = GameState.playing;
            });
          });
        } else {
          _gameState = GameState.victory;
        }
      }
    }
  }

  void _damagePlayer(int dmg, {bool ignoreShield = false}) {
    if (!ignoreShield &&
        (_player.invulnTimer > 0 || _player.shieldActiveTimer > 0)) {
      return;
    }

    if (_player.isSuper && !ignoreShield) {
      _player.isSuper = false;
      _player.invulnTimer = 1.2;
      _screenShake = 7;
      _playSfx();
      return;
    }

    _player.lives = math.max(0, _player.lives - dmg);
    _player.invulnTimer = 1.35;
    _player.vy = -7.5;
    _screenShake = 9;
    _playSfx();
    _spawnParticles(_player.rect.center.dx, _player.rect.center.dy,
        const Color(0xFFEF4444), 12, 3.5);

    if (_player.lives <= 0) {
      _player.state = 'mati';
      _gameState = GameState.gameOver;
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : math.min(0.05, (elapsed - _lastElapsed).inMicroseconds / 1e6);
    _lastElapsed = elapsed;
    _globalTime += dt;

    if (_screenShake > 0) {
      _screenShake = math.max(0, _screenShake - dt * 28);
    }

    if (_gameState == GameState.playing) {
      _updateGame(dt);
    }

    if (mounted) {
      setState(() {});
    }
  }

  void _updateGame(double dt) {
    final diff = difficultySettings[_difficulty]!;

    if (_player.invulnTimer > 0) _player.invulnTimer -= dt;
    if (_player.shieldActiveTimer > 0) _player.shieldActiveTimer -= dt;
    if (_player.shootCooldown > 0) _player.shootCooldown -= dt;
    if (_player.shootFlashTimer > 0) _player.shootFlashTimer -= dt;
    if (_player.landDustTimer > 0) _player.landDustTimer -= dt;
    if (_player.portalCooldown > 0) _player.portalCooldown -= dt;
    if (_player.attackTimer > 0) {
      _player.attackTimer -= dt;
      if (_player.attackTimer <= 0) _player.attackHitSet.clear();
    }

    // Logika Merunduk
    final bool wantsCrouch = _keyDown && _player.onGround;
    if (wantsCrouch && !_player.isCrouching) {
      _player.isCrouching = true;
      _player.y += (_player.standH - _player.crouchH);
      _player.h = _player.crouchH;
      _spawnParticles(_player.x + _player.w / 2, _player.y + _player.h,
          const Color(0xFFE2E8F0), 4, 1.5);
    } else if (!wantsCrouch && _player.isCrouching) {
      final standTest = Rect.fromLTWH(
        _player.x + 2,
        _player.y - (_player.standH - _player.crouchH),
        _player.w - 4,
        _player.standH,
      );
      final blockedAbove =
          _activeZone.solids.any((s) => standTest.overlaps(s.rect));
      if (!blockedAbove) {
        _player.y -= (_player.standH - _player.crouchH);
        _player.h = _player.standH;
        _player.isCrouching = false;
      }
    }

    // Gerak Horizontal
    final double speed = _player.isCrouching ? 2.8 : 5.4;
    if (_keyLeft) {
      _player.vx = -speed;
      _player.facing = -1;
    } else if (_keyRight) {
      _player.vx = speed;
      _player.facing = 1;
    } else {
      _player.vx *= 0.78;
      if (_player.vx.abs() < 0.15) _player.vx = 0;
    }

    // Lompat & Lompat Ganda
    if (_jumpPressed) {
      _jumpPressed = false;
      if (_player.isCrouching) {
        final standTest = Rect.fromLTWH(
          _player.x + 2,
          _player.y - (_player.standH - _player.crouchH),
          _player.w - 4,
          _player.standH,
        );
        if (!_activeZone.solids.any((s) => standTest.overlaps(s.rect))) {
          _player.y -= (_player.standH - _player.crouchH);
          _player.h = _player.standH;
          _player.isCrouching = false;
        }
      }
      if (!_player.isCrouching) {
        if (_player.onGround) {
          _player.vy = -12.6;
          _player.onGround = false;
          _player.jumpsLeft = 1;
          _playSfx();
          _spawnParticles(_player.x + _player.w / 2, _player.y + _player.h,
              const Color(0xFFE2E8F0), 6, 2.0);
        } else if (_player.jumpsLeft > 0) {
          _player.vy = -11.4;
          _player.jumpsLeft = 0;
          _player.state = 'lompat_ganda';
          _playSfx();
          _spawnParticles(_player.x + _player.w / 2, _player.y + _player.h,
              const Color(0xFF38BDF8), 10, 3.0);
        }
      }
    }

    // Pintu Dunia Bawah Tanah
    if (_player.portalCooldown <= 0) {
      if (!_activeZone.isUnderground &&
          _keyDown &&
          _player.rect.overlaps(Rect.fromLTWH(
              _portalInRect.left,
              _portalInRect.top - 16,
              _portalInRect.width,
              _portalInRect.height + 16))) {
        _switchWorldZone(true);
        return;
      } else if (_activeZone.isUnderground &&
          _activeZone.exitPortal != null &&
          _player.rect.overlaps(_activeZone.exitPortal!)) {
        _switchWorldZone(false);
        return;
      }
    }

    // Checkpoint
    if (!_activeZone.isUnderground &&
        !_checkpointActivated &&
        _player.rect.overlaps(_checkpointRect)) {
      _checkpointActivated = true;
      _playSfx();
      _spawnParticles(_checkpointRect.center.dx, _checkpointRect.top + 20,
          const Color(0xFF4ADE80), 16, 3.5);
    }

    // Perisai Pertahanan
    if (_shieldPressed) {
      _shieldPressed = false;
      if (_player.shieldCharges > 0 && _player.shieldActiveTimer <= 0) {
        _player.shieldCharges -= 1;
        _player.shieldActiveTimer = 5.0;
        _playSfx();
        _spawnParticles(_player.rect.center.dx, _player.rect.center.dy,
            const Color(0xFF38BDF8), 14, 3.5);
      }
    }

    // Tebasan Cahaya Biru
    if (_attackPressed) {
      _attackPressed = false;
      if (_player.attackTimer <= 0) {
        _player.attackTimer = _player.attackDuration;
        _player.attackHitSet.clear();
        _playSfx();
      }
    }

    // Tembak Bola Api
    if (_shootPressed) {
      _shootPressed = false;
      if (_player.shootCooldown <= 0) {
        _player.shootCooldown = _player.weaponLevel >= 2 ? 0.22 : 0.30;
        _player.shootFlashTimer = 0.14;
        _playSfx();
        final double spawnX = _player.facing == 1
            ? _player.x + _player.w + 4
            : _player.x - 18;
        final double spawnY = _player.y + _player.h * 0.44;
        if (_player.weaponLevel >= 2) {
          for (final vy in [-1.6, 0.0, 1.6]) {
            _projectiles.add(Projectile(
              owner: 'player',
              x: spawnX,
              y: spawnY,
              w: 18,
              h: 14,
              vx: _player.facing * 11.0,
              vy: vy,
              life: 1.3,
              dmg: 2,
            ));
          }
        } else {
          _projectiles.add(Projectile(
            owner: 'player',
            x: spawnX,
            y: spawnY,
            w: 16,
            h: 12,
            vx: _player.facing * 10.0,
            vy: 0,
            life: 1.3,
            dmg: 1,
          ));
        }
      }
    }

    // Gravitasi & Kolisi Solid
    final bool wasGround = _player.onGround;
    _player.vy = math.min(15.0, _player.vy + 0.62);

    _player.x += _player.vx;
    if (_player.x < 0) _player.x = 0;
    if (_player.x + _player.w > _activeZone.width) {
      _player.x = _activeZone.width - _player.w;
    }

    if (!_activeZone.isUnderground &&
        !_bossGateUnlocked &&
        _player.rect.overlaps(_bossGateRect)) {
      if (_player.vx > 0) _player.x = _bossGateRect.left - _player.w;
    }

    for (final s in _activeZone.solids) {
      if (_player.rect.overlaps(s.rect)) {
        if (_player.vx > 0) {
          _player.x = s.x - _player.w;
        } else if (_player.vx < 0) {
          _player.x = s.x + s.w;
        }
      }
    }

    _player.y += _player.vy;
    _player.onGround = false;

    for (int i = _activeZone.solids.length - 1; i >= 0; i--) {
      final s = _activeZone.solids[i];
      if (_player.rect.overlaps(s.rect)) {
        if (_player.vy > 0) {
          if (s.type == 'kotak' && _player.vy > 7.5) {
            _player.vy = -8.5;
            _breakCrate(i);
          } else {
            _player.y = s.y - _player.h;
            if (!wasGround && _player.vy > 5) {
              _player.landDustTimer = 0.16;
              _spawnParticles(_player.x + _player.w / 2, _player.y + _player.h,
                  const Color(0xFFF1F5F9), 5, 2.0);
            }
            _player.vy = 0;
            _player.onGround = true;
            _player.jumpsLeft = 2;
          }
        } else if (_player.vy < 0) {
          _player.y = s.y + s.h;
          _player.vy = 0;
          if (s.type == 'kotak') _breakCrate(i);
        }
      }
    }

    // Jatuh Jurang
    if (_player.y > worldViewH + 50) {
      _damagePlayer(1, ignoreShield: true);
      if (_player.lives > 0) {
        final double safeX = (!_activeZone.isUnderground &&
                _checkpointActivated &&
                _cameraX > _checkpointRect.left - 100)
            ? _checkpointRect.left
            : math.max(70, _cameraX + 60);
        _player
          ..x = safeX
          ..y = 120
          ..vx = 0
          ..vy = 0;
      }
    }

    // Animasi Karakter
    _player.animTime += dt;
    if (_player.invulnTimer > 0.75) {
      _player.state = 'kena_hit';
    } else if (_player.attackTimer > 0) {
      _player.state = 'serang';
    } else if (_player.shootFlashTimer > 0) {
      _player.state = 'tembak';
    } else if (_player.isCrouching) {
      _player.state = 'turun';
    } else if (!_player.onGround) {
      _player.state = _player.jumpsLeft == 0 ? 'lompat_ganda' : 'melompat';
    } else if (_player.landDustTimer > 0) {
      _player.state = 'turun';
    } else if (_player.vx.abs() > 3.6) {
      _player.state = 'lari';
    } else if (_player.vx.abs() > 0.3) {
      _player.state = 'jalan';
    } else {
      _player.state = 'diam';
    }

    // Hitbox Tebasan
    if (_player.attackTimer > 0) {
      final double range = _player.weaponLevel >= 2 ? 58 : 48;
      final slashBox = Rect.fromLTWH(
        _player.facing == 1 ? _player.x + _player.w - 4 : _player.x - range + 4,
        _player.y - 6,
        range,
        _player.h + 10,
      );

      for (int i = _activeZone.solids.length - 1; i >= 0; i--) {
        if (_activeZone.solids[i].type == 'kotak' &&
            slashBox.overlaps(_activeZone.solids[i].rect)) {
          _breakCrate(i);
        }
      }
      for (int i = _activeZone.enemies.length - 1; i >= 0; i--) {
        final e = _activeZone.enemies[i];
        if (!_player.attackHitSet.contains(e) && slashBox.overlaps(e.rect)) {
          _player.attackHitSet.add(e);
          _damageEnemy(
              i, (_player.isSuper ? 3 : 2) + (_player.weaponLevel - 1));
        }
      }
    }

    // Proyektil
    for (int i = _projectiles.length - 1; i >= 0; i--) {
      final pr = _projectiles[i];
      pr.x += pr.vx;
      pr.y += pr.vy;
      pr.life -= dt;
      bool remove = pr.life <= 0;

      for (int si = _activeZone.solids.length - 1; si >= 0; si--) {
        if (pr.rect.overlaps(_activeZone.solids[si].rect)) {
          if (pr.owner == 'player' && _activeZone.solids[si].type == 'kotak') {
            _breakCrate(si);
          }
          _spawnParticles(pr.x, pr.y, const Color(0xFFFB923C), 5, 2.5);
          remove = true;
          break;
        }
      }

      if (!remove && pr.owner == 'player') {
        for (int ei = _activeZone.enemies.length - 1; ei >= 0; ei--) {
          if (pr.rect.overlaps(_activeZone.enemies[ei].rect)) {
            _damageEnemy(ei, pr.dmg);
            _spawnParticles(pr.x, pr.y, const Color(0xFFFACC15), 7, 3.0);
            remove = true;
            break;
          }
        }
      } else if (!remove && pr.owner == 'boss') {
        if (pr.rect.overlaps(_player.rect)) {
          if (_player.shieldActiveTimer > 0) {
            pr.owner = 'player';
            pr.vx = -pr.vx * 1.3;
            pr.dmg = 3;
            _playSfx();
          } else {
            _damagePlayer(1);
            remove = true;
          }
        }
      }

      if (remove) _projectiles.removeAt(i);
    }

    // Pengambilan Item
    for (int i = _activeZone.items.length - 1; i >= 0; i--) {
      final it = _activeZone.items[i];
      if (!_player.rect.overlaps(it.rect)) continue;

      if (it.type == 'koin' ||
          it.type == 'permata' ||
          it.type == 'bintang' ||
          it.type == 'kunci') {
        _missionProgress[it.type] = (_missionProgress[it.type] ?? 0) + 1;
        _playSfx();
        _spawnParticles(
            it.x + 14, it.y + 14, const Color(0xFFFACC15), 8, 2.5);
        _checkMissionComplete();
      } else if (it.type == 'nyawa') {
        _player.lives = math.min(_player.maxLives, _player.lives + 1);
        _playSfx();
        _spawnParticles(
            it.x + 14, it.y + 14, const Color(0xFFEF4444), 10, 3.0);
      } else if (it.type == 'jamur') {
        _player.isSuper = true;
        _playSfx();
        _spawnParticles(
            it.x + 14, it.y + 14, const Color(0xFFEF4444), 12, 3.5);
      } else if (it.type == 'senjata_api') {
        _player.weaponLevel = math.min(3, _player.weaponLevel + 1);
        _playSfx();
        _spawnParticles(
            it.x + 14, it.y + 14, const Color(0xFFF97316), 14, 3.5);
      } else if (it.type == 'perisai') {
        _player.shieldCharges += 1;
        _player.shieldActiveTimer = 5.0;
        _playSfx();
        _spawnParticles(
            it.x + 14, it.y + 14, const Color(0xFF38BDF8), 14, 3.5);
      }
      _activeZone.items.removeAt(i);
    }

    // Jebakan
    for (final hz in _activeZone.hazards) {
      if (_player.rect.overlaps(hz.rect)) {
        _damagePlayer(1);
      }
    }

    // AI Musuh & Boss
    for (int i = _activeZone.enemies.length - 1; i >= 0; i--) {
      final e = _activeZone.enemies[i];
      if (e.hitFlash > 0) e.hitFlash -= dt;

      if (e.type == 'kelelawar') {
        e.x += e.vx;
        e.y = e.baseY + math.sin(_globalTime * 5 + e.x * 0.02) * 26;
        if (e.x <= e.minX) {
          e.vx = e.vx.abs();
          e.facing = 1;
        }
        if (e.x >= e.maxX) {
          e.vx = -e.vx.abs();
          e.facing = -1;
        }
      } else if (e.type.startsWith('boss_')) {
        e.x += e.vx;
        if (e.x <= e.minX) {
          e.vx = e.vx.abs();
          e.facing = 1;
        }
        if (e.x >= e.maxX) {
          e.vx = -e.vx.abs();
          e.facing = -1;
        }

        final dist = _player.x - e.x;
        if (dist.abs() < 880) {
          e.facing = dist > 0 ? 1 : -1;
          e.actionTimer -= dt;
          if (e.actionTimer <= 0) {
            e.actionTimer = e.isFinalBoss
                ? diff.bossFireInterval * 0.85
                : diff.bossFireInterval;
            _playSfx();
            final double bx = e.facing == 1 ? e.x + e.w : e.x - 22;
            final double spdProj = 7.0 * diff.bossSpeedMult;

            if (e.isFinalBoss) {
              _projectiles.add(Projectile(
                  owner: 'boss',
                  x: bx,
                  y: 404,
                  w: 24,
                  h: 20,
                  vx: e.facing * spdProj,
                  vy: 0,
                  life: 2.6));
              _projectiles.add(Projectile(
                  owner: 'boss',
                  x: bx,
                  y: 432,
                  w: 24,
                  h: 20,
                  vx: e.facing * spdProj * 0.9,
                  vy: 0,
                  life: 2.6));
            } else {
              final double by =
                  _rng.nextBool() ? 404.0 : e.y + e.h * 0.45;
              _projectiles.add(Projectile(
                owner: 'boss',
                x: bx,
                y: by,
                w: 24,
                h: 20,
                vx: e.facing * spdProj,
                vy: e.type == 'boss_naga'
                    ? (_rng.nextDouble() - 0.4) * 1.6
                    : 0,
                life: 2.5,
              ));
            }
          }
        }
      } else {
        e.x += e.vx;
        if (e.x <= e.minX) {
          e.vx = e.vx.abs();
          e.facing = 1;
        }
        if (e.x >= e.maxX) {
          e.vx = -e.vx.abs();
          e.facing = -1;
        }
      }

      if (_player.rect.overlaps(e.rect)) {
        final bool stomp =
            _player.vy > 1.5 && (_player.y + _player.h - _player.vy) <= e.y + 20;
        if (stomp) {
          _player.vy = -10.5;
          _player.jumpsLeft = 1;
          _damageEnemy(i, _player.isSuper ? 2 : 1);
        } else {
          _damagePlayer(1);
        }
      }
    }

    // Partikel
    for (int i = _particles.length - 1; i >= 0; i--) {
      final pt = _particles[i];
      pt.x += pt.vx;
      pt.y += pt.vy;
      pt.vy += 0.18;
      pt.life -= dt;
      if (pt.life <= 0) _particles.removeAt(i);
    }

    // Kamera Dinamis
    final double targetCam = _player.x - _viewW * 0.32;
    _cameraX += (targetCam - _cameraX) * 0.14;
    _cameraX = _cameraX.clamp(0.0, math.max(0.0, _activeZone.width - _viewW));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final cssW = math.max(320.0, constraints.maxWidth);
          final cssH = math.max(240.0, constraints.maxHeight);
          final aspect = cssW / cssH;
          _viewH = aspect < 1 ? 620.0 : worldViewH;
          _viewW = _viewH * aspect;

          return Stack(
            children: [
              // 1. Kanvas Dunia Permainan
              Positioned.fill(
                child: CustomPaint(
                  painter: GameWorldPainter(
                    viewW: _viewW,
                    viewH: _viewH,
                    worldViewH: worldViewH,
                    cameraX: _cameraX,
                    globalTime: _globalTime,
                    screenShake: _screenShake,
                    lvlCfg: _lvlCfg,
                    activeZone: _activeZone,
                    portalInRect: _portalInRect,
                    checkpointRect: _checkpointRect,
                    checkpointActivated: _checkpointActivated,
                    bossGateRect: _bossGateRect,
                    bossGateUnlocked: _bossGateUnlocked,
                    missionProgress: _missionProgress,
                    player: _player,
                    projectiles: _projectiles,
                    particles: _particles,
                  ),
                ),
              ),

              // 2. HUD Minimalis Atas
              if (_gameState != GameState.menu)
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    child: _buildHud(),
                  ),
                ),

              // 3. Kontrol Stik Virtual Ergonomis Tanpa Teks (Kiri: Kiri/Kanan/Bawah, Kanan: Perisai/Tembak/Tebas/Lompat)
      if (_gameState == GameState.playing)
        SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 14, 8),
              child: _buildTouchControls(),
            ),
          ),
        ),

      // 4. Menu Utama Super Simpel
              if (_gameState == GameState.menu) _buildMainMenu(),

              // 5. Overlay Pop-Up (Jeda / Tamat / Coba Lagi)
              if (_gameState == GameState.paused ||
                  _gameState == GameState.victory ||
                  _gameState == GameState.gameOver)
                _buildModalOverlay(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHud() {
    final boss = _activeZone.enemies
        .where((e) => e.type.startsWith('boss_'))
        .firstOrNull;
    final showBossHp = boss != null && (_player.x - boss.x).abs() < 980;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Kiri Atas: Nyawa, Perisai, Senjata, & HP Boss
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A).withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF334155)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < _player.maxLives; i++)
                    Opacity(
                      opacity: i < _player.lives ? 1.0 : 0.25,
                      child: const Text('❤️', style: TextStyle(fontSize: 13)),
                    ),
                  if (_player.shieldCharges > 0 ||
                      _player.shieldActiveTimer > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0EA5E9).withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF38BDF8)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.shield,
                              size: 13, color: Color(0xFF38BDF8)),
                          const SizedBox(width: 2),
                          Text('${_player.shieldCharges}',
                              style: const TextStyle(
                                  color: Color(0xFFBAE6FD),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11)),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF97316).withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFB923C)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.local_fire_department,
                            size: 13, color: Color(0xFFFB923C)),
                        Text('Lv.${_player.weaponLevel}',
                            style: const TextStyle(
                                color: Color(0xFFFED7AA),
                                fontWeight: FontWeight.bold,
                                fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (showBossHp) ...[
              const SizedBox(height: 4),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEF4444)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_lvlCfg.bossIcon,
                        style: const TextStyle(fontSize: 13)),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 120,
                      height: 9,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: (boss.hp / boss.maxHp).clamp(0.0, 1.0),
                          backgroundColor: const Color(0xFF1E293B),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFFEF4444)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),

        // Tengah Atas: Tracker Misi Item
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A).withValues(alpha: 0.82),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFACC15)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < _lvlCfg.mission.length; i++) ...[
                if (i > 0)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 5),
                    child:
                        Text('|', style: TextStyle(color: Color(0xFF475569))),
                  ),
                Builder(builder: (_) {
                  final m = _lvlCfg.mission[i];
                  final cur =
                      math.min(_missionProgress[m.type] ?? 0, m.req);
                  final done = cur >= m.req;
                  return Text(
                    '${m.icon} $cur/${m.req}',
                    style: TextStyle(
                      color: done ? const Color(0xFF4ADE80) : Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  );
                }),
              ],
            ],
          ),
        ),

        // Kanan Atas: Level Badge, Tombol Mute & Home
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFFACC15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFEF08A)),
              ),
              child: Text(
                'LV $_currentLevelNum/$totalLevels',
                style: const TextStyle(
                  color: Color(0xFF0F172A),
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 6),
            _HudIconButton(
              icon: _muted ? Icons.volume_off : Icons.volume_up,
              iconColor: _muted ? const Color(0xFFF87171) : Colors.white,
              onTap: () => setState(() => _muted = !_muted),
            ),
            const SizedBox(width: 6),
            _HudIconButton(
              icon: Icons.home_rounded,
              onTap: () => setState(() => _gameState = GameState.paused),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTouchControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Cluster D-Pad Kiri lebih besar & melebar agar jari leluasa menekan
        SizedBox(
          width: 214,
          height: 122,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 2,
                child: _VirtualStickButton(
                  size: 64,
                  icon: Icons.chevron_left_rounded,
                  iconSize: 38,
                  color: Colors.transparent,
                  borderColor: Colors.white.withValues(alpha: 0.45),
                  onDown: () => _keyLeft = true,
                  onUp: () => _keyLeft = false,
                ),
              ),
              Positioned(
                right: 0,
                top: 2,
                child: _VirtualStickButton(
                  size: 64,
                  icon: Icons.chevron_right_rounded,
                  iconSize: 38,
                  color: Colors.transparent,
                  borderColor: Colors.white.withValues(alpha: 0.45),
                  onDown: () => _keyRight = true,
                  onUp: () => _keyRight = false,
                ),
              ),
              Positioned(
                left: 77,
                bottom: 0,
                child: _VirtualStickButton(
                  size: 60,
                  icon: Icons.keyboard_arrow_down_rounded,
                  iconSize: 36,
                  color: Colors.transparent,
                  borderColor: const Color(0xFFFACC15).withValues(alpha: 0.55),
                  onDown: () => _keyDown = true,
                  onUp: () => _keyDown = false,
                ),
              ),
            ],
          ),
        ),

        // Cluster Aksi Kanan transparan dengan garis lingkaran tipis
        SizedBox(
          width: 162,
          height: 120,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 4,
                child: _VirtualStickButton(
                  size: 46,
                  icon: Icons.shield_rounded,
                  iconSize: 22,
                  color: Colors.transparent,
                  borderColor: const Color(0xFFBAE6FD).withValues(alpha: 0.48),
                  onDown: () => _shieldPressed = true,
                  onUp: () {},
                ),
              ),
              Positioned(
                left: 8,
                bottom: 0,
                child: _VirtualStickButton(
                  size: 50,
                  icon: Icons.local_fire_department_rounded,
                  iconSize: 26,
                  color: Colors.transparent,
                  borderColor: const Color(0xFFFED7AA).withValues(alpha: 0.50),
                  onDown: () => _shootPressed = true,
                  onUp: () {},
                ),
              ),
              Positioned(
                right: 54,
                top: 0,
                child: _VirtualStickButton(
                  size: 50,
                  icon: Icons.flash_on_rounded,
                  iconSize: 26,
                  color: Colors.transparent,
                  borderColor: const Color(0xFFC7D2FE).withValues(alpha: 0.50),
                  onDown: () => _attackPressed = true,
                  onUp: () {},
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: _VirtualStickButton(
                  size: 62,
                  icon: Icons.keyboard_double_arrow_up_rounded,
                  iconSize: 34,
                  color: Colors.transparent,
                  borderColor: const Color(0xFFA7F3D0).withValues(alpha: 0.55),
                  onDown: () => _jumpPressed = true,
                  onUp: () {},
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMainMenu() {
    final previewCfg = _buildLevelConfig(_selectedMenuLevel);

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF38BDF8),
            Color(0xFF7DD3FC),
            Color(0xFF34D399),
          ],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Preview Animasi Karakter Utama
              SizedBox(
                width: 96,
                height: 96,
                child: CustomPaint(
                  painter: HeroPreviewPainter(time: _globalTime),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'PETUALANGAN CERIA',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: 1.2,
                  shadows: [
                    Shadow(
                        color: Color(0xFF0F172A),
                        offset: Offset(0, 3),
                        blurRadius: 4),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Pemilih Stage 1 - 50
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(18),
                  border:
                      Border.all(color: const Color(0xFFFACC15), width: 2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _selectedMenuLevel = _selectedMenuLevel > 1
                              ? _selectedMenuLevel - 1
                              : _unlockedMaxLevel;
                        });
                      },
                      icon: const Icon(Icons.chevron_left_rounded,
                          color: Colors.white),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Column(
                        children: [
                          Text(
                            'STAGE $_selectedMenuLevel / $totalLevels',
                            style: const TextStyle(
                              color: Color(0xFFFACC15),
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            '${previewCfg.theme.icon} ${previewCfg.bossIcon}',
                            style: const TextStyle(fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _selectedMenuLevel =
                              _selectedMenuLevel < _unlockedMaxLevel
                                  ? _selectedMenuLevel + 1
                                  : 1;
                        });
                      },
                      icon: const Icon(Icons.chevron_right_rounded,
                          color: Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 3 Pilihan Tingkat Kesulitan (Mudah -> Sedang -> Sulit)
              Wrap(
                spacing: 12,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  _DifficultyButton(
                    label: 'MUDAH',
                    color: const Color(0xFF10B981),
                    borderColor: const Color(0xFFA7F3D0),
                    onTap: () => _startGame(Difficulty.easy),
                  ),
                  _DifficultyButton(
                    label: 'SEDANG',
                    color: const Color(0xFFF59E0B),
                    borderColor: const Color(0xFFFDE68A),
                    onTap: () => _startGame(Difficulty.medium),
                  ),
                  _DifficultyButton(
                    label: 'SULIT',
                    color: const Color(0xFFF43F5E),
                    borderColor: const Color(0xFFFECDD3),
                    onTap: () => _startGame(Difficulty.hard),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _startGame(Difficulty diff) {
    _playSfx();
    setState(() {
      _difficulty = diff;
      _loadLevel(_selectedMenuLevel, keepGear: false);
      _gameState = GameState.playing;
    });
  }

  Widget _buildModalOverlay() {
    String icon = '⏸️';
    String title = 'JEDA';
    Color titleColor = const Color(0xFF1E293B);

    if (_gameState == GameState.victory) {
      icon = '🏆';
      title = 'TAMAT 50 STAGE!';
      titleColor = const Color(0xFF059669);
    } else if (_gameState == GameState.gameOver) {
      icon = '💫';
      title = 'COBA LAGI';
      titleColor = const Color(0xFFE11D48);
    }

    return Container(
      color: const Color(0xFF020617).withValues(alpha: 0.75),
      child: Center(
        child: Container(
          width: 280,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFFFACC15), width: 4),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(icon, style: const TextStyle(fontSize: 40)),
              const SizedBox(height: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_gameState == GameState.paused) ...[
                    Expanded(
                      child: _ModalIconButton(
                        icon: Icons.play_arrow_rounded,
                        color: const Color(0xFF10B981),
                        onTap: () =>
                            setState(() => _gameState = GameState.playing),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: _ModalIconButton(
                      icon: Icons.refresh_rounded,
                      color: const Color(0xFFF59E0B),
                      onTap: () {
                        setState(() {
                          _loadLevel(_currentLevelNum, keepGear: false);
                          _gameState = GameState.playing;
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ModalIconButton(
                      icon: Icons.home_rounded,
                      color: const Color(0xFF0EA5E9),
                      onTap: () {
                        setState(() {
                          _selectedMenuLevel = _currentLevelNum;
                          _gameState = GameState.menu;
                        });
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// KOMPONEN WIDGET TOMBOL ERGONOMIS
// ============================================================================
class _HudIconButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  const _HudIconButton({
    required this.icon,
    this.iconColor = Colors.white,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A).withValues(alpha: 0.82),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: const Color(0xFF475569)),
        ),
        child: Icon(icon, color: iconColor, size: 19),
      ),
    );
  }
}

class _VirtualStickButton extends StatefulWidget {
  final double size;
  final IconData icon;
  final double iconSize;
  final Color color;
  final Color borderColor;
  final VoidCallback onDown;
  final VoidCallback onUp;

  const _VirtualStickButton({
    required this.size,
    required this.icon,
    required this.iconSize,
    required this.color,
    required this.borderColor,
    required this.onDown,
    required this.onUp,
  });

  @override
  State<_VirtualStickButton> createState() => _VirtualStickButtonState();
}

class _VirtualStickButtonState extends State<_VirtualStickButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) {
        setState(() => _pressed = true);
        widget.onDown();
      },
      onPointerUp: (_) {
        setState(() => _pressed = false);
        widget.onUp();
      },
      onPointerCancel: (_) {
        setState(() => _pressed = false);
        widget.onUp();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 60),
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _pressed
                ? widget.borderColor.withValues(alpha: 0.14)
                : Colors.transparent,
            border: Border.all(
              color: _pressed
                  ? widget.borderColor.withValues(alpha: 0.85)
                  : widget.borderColor,
              width: _pressed ? 2.2 : 1.5,
            ),
          ),
          child: Icon(
            widget.icon,
            color: Colors.white.withValues(alpha: _pressed ? 0.90 : 0.65),
            size: widget.iconSize,
          ),
        ),
      ),
    );
  }
}

class _DifficultyButton extends StatelessWidget {
  final String label;
  final Color color;
  final Color borderColor;
  final VoidCallback onTap;

  const _DifficultyButton({
    required this.label,
    required this.color,
    required this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 136,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor, width: 2.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x550F172A),
              offset: Offset(0, 4),
              blurRadius: 0,
            ),
          ],
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 16,
            letterSpacing: 1.0,
          ),
        ),
      ),
    );
  }
}

class _ModalIconButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ModalIconButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x440F172A),
              offset: Offset(0, 4),
              blurRadius: 0,
            ),
          ],
        ),
        child: Icon(icon, color: Colors.white, size: 30),
      ),
    );
  }
}

// ============================================================================
// CUSTOM PAINTER: GAMBAR VEKTOR KARAKTER, MUSUH, BOSS & LINGKUNGAN
// ============================================================================
class HeroPreviewPainter extends CustomPainter {
  final double time;

  HeroPreviewPainter({required this.time});

  @override
  void paint(Canvas canvas, Size size) {
    final dummy = Player()
      ..x = 28
      ..y = 32
      ..w = 40
      ..h = 60
      ..state = 'victory'
      ..animTime = time;
    GameWorldPainter.drawHero(canvas, dummy, time);
  }

  @override
  bool shouldRepaint(covariant HeroPreviewPainter oldDelegate) => true;
}

class GameWorldPainter extends CustomPainter {
  final double viewW;
  final double viewH;
  final double worldViewH;
  final double cameraX;
  final double globalTime;
  final double screenShake;
  final LevelConfig lvlCfg;
  final WorldZone activeZone;
  final Rect portalInRect;
  final Rect checkpointRect;
  final bool checkpointActivated;
  final Rect bossGateRect;
  final bool bossGateUnlocked;
  final Map<String, int> missionProgress;
  final Player player;
  final List<Projectile> projectiles;
  final List<Particle> particles;

  GameWorldPainter({
    required this.viewW,
    required this.viewH,
    required this.worldViewH,
    required this.cameraX,
    required this.globalTime,
    required this.screenShake,
    required this.lvlCfg,
    required this.activeZone,
    required this.portalInRect,
    required this.checkpointRect,
    required this.checkpointActivated,
    required this.bossGateRect,
    required this.bossGateUnlocked,
    required this.missionProgress,
    required this.player,
    required this.projectiles,
    required this.particles,
  });

  static void _drawCircle(Canvas c, double x, double y, double r, Color fill,
      {Color stroke = const Color(0xFF1E1B18), double lw = 2.5}) {
    final pFill = Paint()..color = fill;
    c.drawCircle(Offset(x, y), r, pFill);
    if (lw > 0) {
      final pStroke = Paint()
        ..color = stroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = lw;
      c.drawCircle(Offset(x, y), r, pStroke);
    }
  }

  static void _drawRRect(
      Canvas c, double x, double y, double w, double h, double r, Color fill,
      {Color stroke = const Color(0xFF1E1B18), double lw = 2.5}) {
    final rr = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h), Radius.circular(r));
    c.drawRRect(rr, Paint()..color = fill);
    if (lw > 0) {
      c.drawRRect(
        rr,
        Paint()
          ..color = stroke
          ..style = PaintingStyle.stroke
          ..strokeWidth = lw,
      );
    }
  }

  /// Menggambar Karakter Utama lengkap sesuai lembar sprite
  static void drawHero(Canvas c, Player p, double time) {
    c.save();
    final double cx = p.x + p.w / 2;
    final double by = p.y + p.h;
    c.translate(cx, by);

    // Kubah Perisai Pertahanan Aktif
    if (p.shieldActiveTimer > 0 && p.state != 'mati') {
      final double pulse = math.sin(time * 12) * 3;
      c.drawCircle(
        const Offset(0, -34),
        44 + pulse,
        Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.24),
      );
      c.drawCircle(
        const Offset(0, -34),
        44 + pulse,
        Paint()
          ..color = const Color(0xFF38BDF8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }

    final double scale = p.isSuper ? 1.2 : 1.0;
    c.scale(p.facing * scale, scale);

    final String st = p.state;
    final double walkCycle = math.sin(p.animTime * 15);
    final double runCycle = math.sin(p.animTime * 21);

    double bodyY = -36;
    double headY = -58;
    double tilt = 0;

    if (st == 'diam') {
      bodyY += math.sin(time * 4) * 1.5;
      headY += math.sin(time * 4) * 1.8;
    } else if (st == 'jalan') {
      bodyY += walkCycle.abs() * -2.5;
      headY += walkCycle.abs() * -2.5;
      tilt = 0.06;
    } else if (st == 'lari') {
      bodyY += runCycle.abs() * -3.5;
      headY += runCycle.abs() * -3.5;
      tilt = 0.16;
    } else if (st == 'melompat' || st == 'lompat_ganda') {
      tilt = -0.08;
    } else if (st == 'turun') {
      bodyY = -20;
      headY = -38;
      tilt = 0.24;
    } else if (st == 'serang') {
      tilt = 0.22;
    } else if (st == 'kena_hit') {
      tilt = -0.24;
    } else if (st == 'mati') {
      _drawRRect(c, -34, -14, 22, 12, 5, const Color(0xFF6B3E26));
      _drawRRect(c, -22, -16, 24, 14, 5, const Color(0xFF2563EB));
      _drawRRect(c, -10, -28, 22, 16, 6, const Color(0xFF7C4A2D));
      _drawRRect(c, -6, -20, 26, 16, 6, const Color(0xFFF8FAFC));
      _drawCircle(c, 20, -16, 15, const Color(0xFFFED7AA));
      _drawRRect(c, 6, -24, 28, 6, 3, const Color(0xFFEF4444));
      final pHalo = Paint()
        ..color = const Color(0xFFFACC15)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      c.drawOval(
          Rect.fromCenter(
              center: Offset(20, -42 + math.sin(time * 6) * 2),
              width: 28,
              height: 8),
          pHalo);
      c.restore();
      return;
    }

    // Efek angin biru saat Lompat Ganda
    if (st == 'lompat_ganda') {
      final pWind = Paint()
        ..color = const Color(0xFF38BDF8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      c.drawArc(
          Rect.fromCircle(center: const Offset(-6, 4), radius: 14),
          0.2,
          math.pi - 0.4,
          false,
          pWind);
      c.drawArc(
          Rect.fromCircle(center: const Offset(8, 8), radius: 11),
          0.2,
          math.pi - 0.4,
          false,
          pWind);
    }

    // Kepulan debu saat merunduk (Turun)
    if (st == 'turun') {
      final pDust = Paint()
        ..color = const Color(0xFFE2E8F0).withValues(alpha: 0.85);
      c.drawCircle(const Offset(-16, -4), 6, pDust);
      c.drawCircle(const Offset(16, -4), 6, pDust);
    }

    // Pita ikat kepala merah berkibar
    final double wave = math.sin(time * 12) * 4;
    final ribbonPath = Path()
      ..moveTo(-12, headY - 4)
      ..quadraticBezierTo(-26, headY - 10 + wave, -34, headY - 2 + wave)
      ..lineTo(-28, headY + 4 + wave)
      ..quadraticBezierTo(-20, headY, -12, headY + 1)
      ..close();
    c.drawPath(ribbonPath, Paint()..color = const Color(0xFFEF4444));
    c.drawPath(
        ribbonPath,
        Paint()
          ..color = const Color(0xFF1E1B18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);

    c.save();
    c.rotate(tilt);

    // Ransel Cokelat
    _drawRRect(c, -22, bodyY - 2, 16, 22, 6, const Color(0xFF7C4A2D));
    _drawRRect(c, -20, bodyY + 5, 12, 10, 3, const Color(0xFF5C341E), lw: 1.8);

    // Kaki
    double legBX = -6, legBY = -18, legFX = 4, legFY = -18;
    if (st == 'jalan' || st == 'lari') {
      final double sw = (st == 'lari' ? runCycle : walkCycle) * 10;
      legBX = -4 - sw;
      legFX = 2 + sw;
      legBY = -18 - math.max(0, -sw * 0.3);
      legFY = -18 - math.max(0, sw * 0.3);
    } else if (st == 'melompat' || st == 'lompat_ganda') {
      legBX = -10;
      legBY = -14;
      legFX = 8;
      legFY = -22;
    } else if (st == 'victory') {
      legFX = 10;
      legFY = -22;
    }

    _drawRRect(c, legBX - 5, legBY, 11, 12, 4, const Color(0xFF1D4ED8));
    _drawRRect(c, legBX - 6, legBY + 9, 15, 9, 4, const Color(0xFF6B3E26));

    // Badan & Rompi Putih + Sabuk Emas
    _drawRRect(c, -11, bodyY, 22, 22, 6, const Color(0xFF6B3E26));
    _drawRRect(c, -10, bodyY, 20, 19, 5, const Color(0xFFF8FAFC));
    _drawRRect(c, -11, bodyY + 17, 22, 6, 2, const Color(0xFF5C341E));
    _drawRRect(c, 1, bodyY + 16, 7, 8, 2, const Color(0xFFFACC15), lw: 2.0);

    // Kaki depan
    _drawRRect(c, legFX - 5, legFY, 12, 12, 4, const Color(0xFF2563EB));
    _drawRRect(c, legFX - 5, legFY + 9, 16, 9, 4, const Color(0xFF7C4A2D));

    // Syal merah
    _drawRRect(c, -12, bodyY - 4, 24, 8, 4, const Color(0xFFEF4444));

    // Kepala & Wajah
    _drawCircle(c, 1, headY, 16, const Color(0xFFFED7AA));
    _drawCircle(c, -13, headY + 2, 4.5, const Color(0xFFFDBA74), lw: 2.0);

    // Mata & Mulut
    c.drawOval(
        Rect.fromCenter(center: Offset(5, headY - 1), width: 5.2, height: 8.4),
        Paint()..color = const Color(0xFF1E1B18));
    c.drawOval(
        Rect.fromCenter(center: Offset(12, headY - 1), width: 4.8, height: 8.0),
        Paint()..color = const Color(0xFF1E1B18));
    c.drawCircle(
        Offset(5.8, headY - 2.5), 1.2, Paint()..color = Colors.white);
    c.drawCircle(
        Offset(12.8, headY - 2.5), 1.1, Paint()..color = Colors.white);

    // Ikat kepala & Rambut runcing cokelat
    _drawRRect(c, -15, headY - 10, 32, 6.5, 3, const Color(0xFFEF4444));
    final hairPath = Path()
      ..moveTo(-16, headY - 6)
      ..lineTo(-22, headY - 15)
      ..lineTo(-12, headY - 17)
      ..lineTo(-14, headY - 27)
      ..lineTo(-2, headY - 22)
      ..lineTo(5, headY - 31)
      ..lineTo(11, headY - 21)
      ..lineTo(22, headY - 25)
      ..lineTo(18, headY - 14)
      ..lineTo(24, headY - 9)
      ..lineTo(14, headY - 7)
      ..quadraticBezierTo(0, headY - 12, -16, headY - 6)
      ..close();
    c.drawPath(hairPath, Paint()..color = const Color(0xFF5C2D16));
    c.drawPath(
        hairPath,
        Paint()
          ..color = const Color(0xFF1E1B18)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);

    // Pose Aksi Tangan
    if (st == 'tembak') {
      _drawRRect(c, 2, bodyY + 2, 16, 8, 4, const Color(0xFFFED7AA));
      _drawRRect(
          c,
          15,
          bodyY + 1,
          12,
          7,
          2,
          p.weaponLevel >= 2
              ? const Color(0xFFDC2626)
              : const Color(0xFF475569));
      if (p.shootFlashTimer > 0) {
        c.drawOval(
            Rect.fromCenter(
                center: Offset(36, bodyY + 4), width: 24, height: 12),
            Paint()..color = const Color(0xFFF97316));
      }
    } else if (st == 'serang') {
      _drawRRect(c, 4, bodyY + 4, 18, 8, 4, const Color(0xFFFED7AA));
      _drawCircle(c, 22, bodyY + 8, 5, const Color(0xFF6B3E26));
      final slashPaint = Paint()
        ..color = const Color(0xFF0EA5E9)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = p.weaponLevel >= 2 ? 10 : 8;
      c.drawArc(
        Rect.fromCircle(
            center: Offset(14, bodyY + 4),
            radius: p.weaponLevel >= 2 ? 40 : 34),
        -1.0,
        1.9,
        false,
        slashPaint,
      );
    } else if (st == 'victory') {
      _drawRRect(c, 4, bodyY - 18, 8, 20, 4, const Color(0xFFFED7AA));
      _drawCircle(c, 8, bodyY - 20, 5.5, const Color(0xFF6B3E26));
    } else {
      final double armSwing =
          (st == 'jalan' || st == 'lari') ? -walkCycle * 5 : 0;
      _drawRRect(
          c, -3 + armSwing, bodyY + 3, 9, 14, 4, const Color(0xFFFED7AA));
      _drawCircle(
          c, 1.5 + armSwing, bodyY + 16, 4.5, const Color(0xFF6B3E26));
    }

    c.restore();
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double renderScale = size.height / viewH;
    canvas.save();
    canvas.scale(renderScale, renderScale);
    final double offsetY = viewH - worldViewH;

    if (screenShake > 0) {
      final rng = math.Random();
      canvas.translate((rng.nextDouble() - 0.5) * screenShake,
          (rng.nextDouble() - 0.5) * screenShake);
    }

    final bool isUG = activeZone.isUnderground;

    // Latar Belakang Langit / Gua Bawah Tanah
    final bgRect = Rect.fromLTWH(0, 0, viewW, viewH);
    final bgShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isUG
          ? [const Color(0xFF090D16), const Color(0xFF1E293B)]
          : [lvlCfg.theme.skyTop, lvlCfg.theme.skyBottom],
    ).createShader(bgRect);
    canvas.drawRect(bgRect, Paint()..shader = bgShader);

    if (!isUG) {
      // Awan Parallax
      final cloudPaint = Paint()..color = Colors.white.withValues(alpha: 0.82);
      for (int i = 0; i < 7; i++) {
        final double cx =
            ((i * 330 - cameraX * 0.16 + globalTime * 10) % (viewW + 280)) -
                140;
        final double cy = 55.0 + (i % 3) * 42;
        canvas.drawCircle(Offset(cx, cy), 22, cloudPaint);
        canvas.drawCircle(Offset(cx + 20, cy - 7), 28, cloudPaint);
        canvas.drawCircle(Offset(cx + 44, cy), 20, cloudPaint);
      }
    }

    canvas.translate(0, offsetY);

    if (!isUG) {
      // Bukit Parallax
      final hillPaint = Paint()
        ..color = lvlCfg.theme.hillColor.withValues(alpha: 0.42);
      final int hillCount = (viewW / 240).ceil() + 3;
      for (int i = -1; i < hillCount; i++) {
        final double hx = i * 240 - (cameraX * 0.32) % 240;
        canvas.drawArc(
          Rect.fromCircle(
              center: Offset(hx + 120, worldViewH - 70), radius: 150),
          math.pi,
          math.pi,
          true,
          hillPaint,
        );
      }
    }

    canvas.save();
    canvas.translate(-cameraX.floorToDouble(), 0);

    // Pipa Dunia Bawah Tanah, Checkpoint & Gerbang Boss
    if (!isUG) {
      _drawPortalPipe(canvas, portalInRect, false);
      _drawCheckpoint(canvas, checkpointRect, checkpointActivated);
      _drawBossGate(canvas, bossGateRect, bossGateUnlocked);
    } else if (activeZone.exitPortal != null) {
      _drawPortalPipe(canvas, activeZone.exitPortal!, true);
    }

    // Blok Solid
    for (final s in activeZone.solids) {
      if (s.x + s.w < cameraX - 60 || s.x > cameraX + viewW + 60) continue;
      _drawBlock(canvas, s, isUG);
    }

    // Jebakan
    for (final hz in activeZone.hazards) {
      if (hz.x + hz.w < cameraX - 60 || hz.x > cameraX + viewW + 60) continue;
      _drawHazard(canvas, hz);
    }

    // Item
    for (final it in activeZone.items) {
      if (it.x + it.w < cameraX - 60 || it.x > cameraX + viewW + 60) continue;
      _drawItem(canvas, it);
    }

    // Musuh & Boss
    for (final e in activeZone.enemies) {
      if (e.x + e.w < cameraX - 160 || e.x > cameraX + viewW + 160) continue;
      _drawEnemy(canvas, e);
    }

    // Proyektil
    for (final pr in projectiles) {
      final isBoss = pr.owner == 'boss';
      _drawCircle(
        canvas,
        pr.x + pr.w / 2,
        pr.y + pr.h / 2,
        isBoss ? 12 : 8,
        isBoss ? const Color(0xFFDC2626) : const Color(0xFFF97316),
      );
      _drawCircle(
        canvas,
        pr.x + pr.w / 2,
        pr.y + pr.h / 2,
        isBoss ? 6 : 4,
        const Color(0xFFFEF08A),
        lw: 0,
      );
    }

    // Karakter Utama
    drawHero(canvas, player, globalTime);

    // Partikel
    for (final pt in particles) {
      final alpha = (pt.life / pt.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(pt.x, pt.y),
        pt.r,
        Paint()..color = pt.color.withValues(alpha: alpha),
      );
    }

    canvas.restore();
    canvas.restore();
  }

  void _drawPortalPipe(Canvas c, Rect r, bool isUnderground) {
    final double cx = r.center.dx;
    final double pulse = math.sin(globalTime * 6) * 3;
    if (!isUnderground) {
      _drawRRect(c, r.left + 6, r.top + 16, r.width - 12, r.height - 16, 4,
          const Color(0xFF15803D));
      _drawRRect(c, r.left, r.top, r.width, 18, 6, const Color(0xFF22C55E));
      c.drawRect(Rect.fromLTWH(r.left + 12, r.top + 3, r.width - 24, 6),
          Paint()..color = const Color(0xFF0F172A));
      final arrow = Path()
        ..moveTo(cx - 10, r.top - 24 + pulse)
        ..lineTo(cx + 10, r.top - 24 + pulse)
        ..lineTo(cx, r.top - 12 + pulse)
        ..close();
      c.drawPath(arrow, Paint()..color = const Color(0xFFFACC15));
    } else {
      _drawRRect(c, r.left + 6, r.top, r.width - 12, r.height - 16, 4,
          const Color(0xFF0284C7));
      _drawRRect(c, r.left, r.bottom - 18, r.width, 18, 6,
          const Color(0xFF38BDF8));
      final arrow = Path()
        ..moveTo(cx - 10, r.bottom + 24 - pulse)
        ..lineTo(cx + 10, r.bottom + 24 - pulse)
        ..lineTo(cx, r.bottom + 12 - pulse)
        ..close();
      c.drawPath(arrow, Paint()..color = const Color(0xFFFEF08A));
    }
  }

  void _drawCheckpoint(Canvas c, Rect r, bool activated) {
    _drawRRect(c, r.left + 12, r.top, 6, r.height, 3,
        const Color(0xFFCBD5E1), lw: 2);
    final flag = Path()
      ..moveTo(r.left + 18, r.top + 4)
      ..lineTo(r.left + 48, r.top + 14)
      ..lineTo(r.left + 18, r.top + 26)
      ..close();
    c.drawPath(
      flag,
      Paint()
        ..color =
            activated ? const Color(0xFF22C55E) : const Color(0xFF94A3B8),
    );
  }

  void _drawBossGate(Canvas c, Rect r, bool unlocked) {
    _drawRRect(c, r.left, r.top, 18, r.height, 5, const Color(0xFF475569));
    _drawRRect(
        c, r.right - 18, r.top, 18, r.height, 5, const Color(0xFF475569));
    _drawRRect(
        c, r.left - 6, r.top - 14, r.width + 12, 22, 8, const Color(0xFF334155));

    if (unlocked) {
      c.drawRect(
        Rect.fromLTWH(r.left + 18, r.top + 8, r.width - 36, r.height - 8),
        Paint()..color = const Color(0xFF10B981).withValues(alpha: 0.65),
      );
    } else {
      c.drawRect(
        Rect.fromLTWH(r.left + 18, r.top + 8, r.width - 36, r.height - 8),
        Paint()..color = const Color(0xFFEF4444).withValues(alpha: 0.25),
      );
      _drawCircle(
          c, r.center.dx, r.bottom - 52, 16, const Color(0xFFFACC15));
    }
  }

  void _drawBlock(Canvas c, SolidBlock s, bool isUG) {
    if (s.type == 'tanah') {
      _drawRRect(c, s.x, s.y, s.w, s.h, 6,
          isUG ? const Color(0xFF334155) : const Color(0xFF854D0E));
      _drawRRect(c, s.x - 1, s.y - 1, s.w + 2, 16, 6,
          isUG ? const Color(0xFF0EA5E9) : const Color(0xFF4ADE80));
    } else if (s.type == 'platform') {
      _drawRRect(c, s.x + 4, s.y + 8, s.w - 8, s.h - 8, 6,
          isUG ? const Color(0xFF334155) : const Color(0xFF854D0E));
      _drawRRect(c, s.x, s.y, s.w, 15, 7,
          isUG ? const Color(0xFF38BDF8) : const Color(0xFF4ADE80));
    } else if (s.type == 'langit_gua') {
      _drawRRect(c, s.x, s.y, s.w, s.h, 6, const Color(0xFF1E293B),
          stroke: const Color(0xFF0F172A));
    } else if (s.type == 'kotak') {
      _drawRRect(c, s.x, s.y, s.w, s.h, 6, const Color(0xFFD97706));
      c.drawCircle(Offset(s.x + s.w / 2, s.y + s.h / 2), 4,
          Paint()..color = const Color(0xFFFEF08A));
    }
  }

  void _drawHazard(Canvas c, HazardBlock hz) {
    if (hz.type == 'jebakan') {
      final int count = math.max(2, (hz.w / 14).floor());
      final double sw = hz.w / count;
      for (int i = 0; i < count; i++) {
        final double sx = hz.x + i * sw;
        final p = Path()
          ..moveTo(sx, hz.y + hz.h)
          ..lineTo(sx + sw / 2, hz.y)
          ..lineTo(sx + sw, hz.y + hz.h)
          ..close();
        c.drawPath(p, Paint()..color = const Color(0xFFCBD5E1));
        c.drawPath(
            p,
            Paint()
              ..color = const Color(0xFF1E1B18)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2);
      }
    } else {
      final double cx = hz.x + hz.w / 2;
      final double by = hz.y + hz.h;
      _drawRRect(c, hz.x + 4, by - 7, hz.w - 8, 7, 3, const Color(0xFF78350F));
      final flame = Path()
        ..moveTo(cx - 14, by - 5)
        ..lineTo(cx, by - 34)
        ..lineTo(cx + 14, by - 5)
        ..close();
      c.drawPath(flame, Paint()..color = const Color(0xFFF97316));
    }
  }

  void _drawItem(Canvas c, GameItem it) {
    final double bob = math.sin(globalTime * 4.5 + it.x * 0.05) * 4;
    final double cx = it.x + it.w / 2;
    final double cy = it.y + it.h / 2 + bob;

    if (it.type == 'koin') {
      _drawCircle(c, cx, cy, 13, const Color(0xFFFACC15));
      _drawRRect(c, cx - 2, cy - 6, 4, 12, 1.5, const Color(0xFFFEF08A),
          lw: 1.2);
    } else if (it.type == 'nyawa') {
      _drawCircle(c, cx, cy, 13, const Color(0xFFEF4444));
    } else if (it.type == 'bintang') {
      _drawCircle(c, cx, cy, 14, const Color(0xFFFACC15));
    } else if (it.type == 'permata') {
      final gem = Path()
        ..moveTo(cx - 10, cy - 11)
        ..lineTo(cx + 10, cy - 11)
        ..lineTo(cx + 16, cy - 2)
        ..lineTo(cx, cy + 14)
        ..lineTo(cx - 16, cy - 2)
        ..close();
      c.drawPath(gem, Paint()..color = const Color(0xFF0EA5E9));
      c.drawPath(
          gem,
          Paint()
            ..color = const Color(0xFF1E1B18)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2);
    } else if (it.type == 'kunci') {
      _drawCircle(c, cx, cy - 7, 8, const Color(0xFFFACC15));
      _drawRRect(c, cx - 2.5, cy, 5, 15, 2, const Color(0xFFFACC15));
    } else if (it.type == 'jamur') {
      _drawRRect(c, cx - 9, cy, 18, 13, 5, const Color(0xFFFED7AA));
      _drawCircle(c, cx, cy - 3, 13, const Color(0xFFEF4444));
    } else if (it.type == 'senjata_api') {
      _drawCircle(c, cx, cy, 15, const Color(0xFFF97316));
      _drawRRect(c, cx - 9, cy - 5, 18, 8, 3, const Color(0xFFDC2626));
    } else if (it.type == 'perisai') {
      _drawCircle(c, cx, cy, 15, const Color(0xFF0284C7));
      _drawCircle(c, cx, cy, 6, const Color(0xFFBAE6FD), lw: 0);
    }
  }

  void _drawEnemy(Canvas c, Enemy e) {
    c.save();
    c.translate(e.x + e.w / 2, e.y + e.h);
    c.scale(e.facing.toDouble(), 1);

    final Color flashColor = const Color(0xFFFFFFFF);
    final bool flash = e.hitFlash > 0;

    if (e.type == 'slime' || e.type == 'boss_slime') {
      final isBoss = e.type == 'boss_slime';
      c.scale(isBoss ? 2.5 : 1.0, isBoss ? 2.5 : 1.0);
      _drawRRect(
          c,
          -18,
          -28,
          36,
          28,
          14,
          flash
              ? flashColor
              : (isBoss ? const Color(0xFF22C55E) : const Color(0xFF65A30D)));
      c.drawCircle(
          const Offset(8, -14), 3, Paint()..color = const Color(0xFF1E1B18));
    } else if (e.type == 'kurakura') {
      _drawRRect(c, -18, -28, 36, 20, 10,
          flash ? flashColor : const Color(0xFF78350F));
      _drawCircle(
          c, 16, -13, 9, flash ? flashColor : const Color(0xFF84CC16));
    } else if (e.type == 'kepiting') {
      _drawRRect(c, -18, -24, 36, 18, 9,
          flash ? flashColor : const Color(0xFFDC2626));
    } else if (e.type == 'kelelawar') {
      _drawCircle(
          c, 0, -16, 12, flash ? flashColor : const Color(0xFF6B21A8));
    } else if (e.type == 'monster' || e.type == 'boss_orc') {
      final isBoss = e.type == 'boss_orc';
      if (isBoss) c.scale(1.85, 1.85);
      _drawRRect(c, -18, -42, 36, 30, 8,
          flash ? flashColor : const Color(0xFF84CC16));
      _drawCircle(
          c, 2, -50, 14, flash ? flashColor : const Color(0xFF84CC16));
    } else if (e.type == 'boss_naga') {
      if (e.isFinalBoss) c.scale(1.22, 1.22);
      _drawRRect(c, -34, -76, 68, 56, 20,
          flash ? flashColor : const Color(0xFFEF4444),
          lw: 3);
      _drawRRect(c, 6, -106, 46, 36, 14,
          flash ? flashColor : const Color(0xFFDC2626),
          lw: 3);
      _drawCircle(c, 32, -92, 5, const Color(0xFFFEF08A));
    }

    c.restore();
  }

  @override
  bool shouldRepaint(covariant GameWorldPainter oldDelegate) => true;
}
