import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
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
        fontFamily: 'sans-serif',
      ),
      home: const GameScreen(),
    );
  }
}

// ============================================================================
// SYNTHESIZER MUSIK BGM & POOL SFX LATENSI RENDAH (ANDROID 12-15+ OPTIMIZED)
// ============================================================================
class RetroAudioEngine {
  final ap.AudioPlayer _bgmPlayer = ap.AudioPlayer();
  final List<ap.AudioPlayer> _sfxPool = [];
  int _poolIndex = 0;
  final Map<String, ap.BytesSource> _sfxSources = {};
  ap.BytesSource? _bgmSource;
  bool _initialized = false;
  bool muted = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      // Konfigurasi AudioContext low-latency untuk Android 12+
      await ap.AudioPlayer.global.setAudioContext(
        ap.AudioContext(
          android: const ap.AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: false,
            contentType: ap.AndroidContentType.sonification,
            usageType: ap.AndroidUsageType.game,
            audioFocus: ap.AndroidAudioFocus.gainTransientMayDuck,
          ),
        ),
      );

      // Siapkan 8 channel AudioPlayer siap pakai agar tidak ada delay pembuatan player
      for (int i = 0; i < 8; i++) {
        final p = ap.AudioPlayer();
        await p.setPlayerMode(ap.PlayerMode.lowLatency);
        await p.setReleaseMode(ap.ReleaseMode.stop);
        _sfxPool.add(p);
      }

      // Musik Latar Petualangan
      _bgmSource = ap.BytesSource(_buildAdventureBgmWav());
      await _bgmPlayer.setReleaseMode(ap.ReleaseMode.loop);
      await _bgmPlayer.setVolume(0.24);
      await _bgmPlayer.setSource(_bgmSource!);

      // Pre-cache seluruh efek suara (gerakan, senjata, koin, perisai, musuh, bos)
      _sfxSources['step'] = ap.BytesSource(_buildSweepWav(140, 95, 0.045, wave: 'triangle', vol: 0.16));
      _sfxSources['crouch'] = ap.BytesSource(_buildSweepWav(240, 120, 0.08, wave: 'sine', vol: 0.28));
      _sfxSources['land'] = ap.BytesSource(_buildSweepWav(160, 75, 0.07, wave: 'triangle', vol: 0.26));
      _sfxSources['jump'] = ap.BytesSource(_buildSweepWav(290, 640, 0.13, wave: 'square', vol: 0.36));
      _sfxSources['double_jump'] = ap.BytesSource(_buildSweepWav(460, 960, 0.16, wave: 'sine', vol: 0.42));
      _sfxSources['slash'] = ap.BytesSource(_buildSweepWav(740, 130, 0.10, wave: 'sawtooth', vol: 0.38));
      _sfxSources['shoot'] = ap.BytesSource(_buildSweepWav(880, 210, 0.11, wave: 'square', vol: 0.35));
      _sfxSources['triple_shoot'] = ap.BytesSource(_buildSweepWav(1080, 260, 0.13, wave: 'sawtooth', vol: 0.38));
      _sfxSources['shield'] = ap.BytesSource(_buildSweepWav(340, 820, 0.20, wave: 'sine', vol: 0.42));
      _sfxSources['reflect'] = ap.BytesSource(_buildNotesWav([660.0, 990.0], 0.055, wave: 'triangle', vol: 0.42));
      _sfxSources['crate'] = ap.BytesSource(_buildSweepWav(190, 60, 0.13, wave: 'square', vol: 0.44));
      _sfxSources['coin'] = ap.BytesSource(_buildNotesWav([987.77, 1318.51], 0.065, wave: 'sine', vol: 0.42));
      _sfxSources['gem'] = ap.BytesSource(_buildNotesWav([880.0, 1174.66, 1760.0], 0.075, wave: 'triangle', vol: 0.44));
      _sfxSources['powerup'] = ap.BytesSource(_buildNotesWav([523.25, 659.25, 783.99, 1046.5], 0.065, wave: 'triangle', vol: 0.44));
      _sfxSources['portal'] = ap.BytesSource(_buildSweepWav(260, 880, 0.22, wave: 'sine', vol: 0.40));
      _sfxSources['hit'] = ap.BytesSource(_buildSweepWav(210, 55, 0.18, wave: 'sawtooth', vol: 0.46));
      _sfxSources['enemy_kill'] = ap.BytesSource(_buildSweepWav(340, 720, 0.13, wave: 'square', vol: 0.40));
      _sfxSources['boss_roar'] = ap.BytesSource(_buildSweepWav(160, 52, 0.25, wave: 'sawtooth', vol: 0.42));
      _sfxSources['victory'] = ap.BytesSource(_buildNotesWav([523.25, 659.25, 783.99, 1046.50, 783.99, 1046.50], 0.10, wave: 'square', vol: 0.42));
      _sfxSources['gameover'] = ap.BytesSource(_buildNotesWav([392.00, 349.23, 329.63, 261.63], 0.15, wave: 'sawtooth', vol: 0.42));
    } catch (_) {}
  }

  Future<void> startBgm() async {
    await init();
    if (muted || _bgmSource == null) return;
    try {
      if (_bgmPlayer.state != ap.PlayerState.playing) {
        await _bgmPlayer.play(_bgmSource!);
      }
    } catch (_) {}
  }

  Future<void> stopBgm() async {
    try {
      if (_bgmPlayer.state == ap.PlayerState.playing) {
        await _bgmPlayer.pause();
      }
    } catch (_) {}
  }

  Future<void> stopAll() async {
    await stopBgm();
    for (final p in _sfxPool) {
      try {
        await p.stop();
      } catch (_) {}
    }
  }

  Future<void> setMuted(bool value) async {
    muted = value;
    if (muted) {
      await stopAll();
    } else {
      await startBgm();
    }
  }

  void playSfx(String name) {
    if (muted || !_initialized || _sfxPool.isEmpty) return;
    final src = _sfxSources[name];
    if (src == null) return;

    final player = _sfxPool[_poolIndex];
    _poolIndex = (_poolIndex + 1) % _sfxPool.length;
    player.stop().then((_) {
      player.play(src, volume: 0.65);
    }).catchError((_) {});
  }

  void dispose() {
    _bgmPlayer.dispose();
    for (final p in _sfxPool) {
      p.dispose();
    }
  }

  // Generator gelombang suara WAV PCM 16-bit mono 22050Hz
  Uint8List _encodeWav(List<double> samples, {int sampleRate = 22050}) {
    final int byteLength = samples.length * 2;
    final ByteData buffer = ByteData(44 + byteLength);

    void writeStr(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        buffer.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeStr(0, 'RIFF');
    buffer.setUint32(4, 36 + byteLength, Endian.little);
    writeStr(8, 'WAVE');
    writeStr(12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little);
    buffer.setUint16(20, 1, Endian.little); // PCM
    buffer.setUint16(22, 1, Endian.little); // Mono
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, sampleRate * 2, Endian.little);
    buffer.setUint16(32, 2, Endian.little);
    buffer.setUint16(34, 16, Endian.little);
    writeStr(36, 'data');
    buffer.setUint32(40, byteLength, Endian.little);

    for (int i = 0; i < samples.length; i++) {
      final int pcm = (samples[i].clamp(-1.0, 1.0) * 32767).round();
      buffer.setInt16(44 + i * 2, pcm, Endian.little);
    }
    return buffer.buffer.asUint8List();
  }

  double _oscillator(double phase, String wave) {
    final double p = phase - phase.floor();
    switch (wave) {
      case 'square':
        return p < 0.5 ? 1.0 : -1.0;
      case 'sawtooth':
        return 2.0 * p - 1.0;
      case 'triangle':
        return 1.0 - 4.0 * (p - 0.5).abs();
      default:
        return math.sin(phase * 2 * math.pi);
    }
  }

  Uint8List _buildSweepWav(double startFreq, double endFreq, double dur,
      {String wave = 'sine', double vol = 0.4}) {
    const int sr = 22050;
    final int count = (sr * dur).round();
    final List<double> samples = List<double>.filled(count, 0);
    double phase = 0;
    for (int i = 0; i < count; i++) {
      final double t = i / count;
      final double freq = startFreq + (endFreq - startFreq) * t;
      phase += freq / sr;
      final double env = (1.0 - t) * (1.0 - t);
      samples[i] = _oscillator(phase, wave) * env * vol;
    }
    return _encodeWav(samples, sampleRate: sr);
  }

  Uint8List _buildNotesWav(List<double> freqs, double noteDur,
      {String wave = 'sine', double vol = 0.4}) {
    const int sr = 22050;
    final int perNote = (sr * noteDur).round();
    final List<double> samples = [];
    for (final f in freqs) {
      double phase = 0;
      for (int i = 0; i < perNote; i++) {
        final double t = i / perNote;
        phase += f / sr;
        final double env = math.sin(math.min(1.0, t * 8) * (math.pi / 2)) * (1.0 - t * 0.7);
        samples.add(_oscillator(phase, wave) * env * vol);
      }
    }
    return _encodeWav(samples, sampleRate: sr);
  }

  Uint8List _buildAdventureBgmWav() {
    const int sr = 22050;
    // Melodi ceria 16 ketukan (C major upbeat platformer)
    const List<double> melody = [
      523.25, 659.25, 783.99, 659.25,
      880.00, 783.99, 659.25, 523.25,
      587.33, 698.46, 880.00, 698.46,
      783.99, 659.25, 587.33, 493.88,
    ];
    const List<double> bass = [
      130.81, 130.81, 164.81, 164.81,
      174.61, 174.61, 130.81, 130.81,
      146.83, 146.83, 174.61, 174.61,
      196.00, 196.00, 196.00, 246.94,
    ];

    const double stepDur = 0.21;
    final int stepSamples = (sr * stepDur).round();
    final List<double> samples = [];
    double phaseM = 0;
    double phaseB = 0;

    for (int step = 0; step < melody.length; step++) {
      final double fm = melody[step];
      final double fb = bass[step];
      for (int i = 0; i < stepSamples; i++) {
        final double t = i / stepSamples;
        phaseM += fm / sr;
        phaseB += fb / sr;
        final double envM = (1.0 - t * 0.65);
        final double mVal = _oscillator(phaseM, 'triangle') * 0.24 * envM;
        final double bVal = _oscillator(phaseB, 'sine') * 0.22;
        samples.add(mVal + bVal);
      }
    }
    return _encodeWav(samples, sampleRate: sr);
  }
}

// ============================================================================
// PENGATURAN TINGKAT KESULITAN & MODEL DATA
// ============================================================================
enum Difficulty { easy, medium, hard }

class DifficultyConfig {
  final String label;
  final Color color;
  final Color borderColor;
  final int lives;
  final double enemySpeedMult;
  final double bossHpMult;
  final double bossSpeedMult;
  final double bossFireInterval;

  const DifficultyConfig({
    required this.label,
    required this.color,
    required this.borderColor,
    required this.lives,
    required this.enemySpeedMult,
    required this.bossHpMult,
    required this.bossSpeedMult,
    required this.bossFireInterval,
  });
}

const Map<Difficulty, DifficultyConfig> kDifficultyConfigs = {
  Difficulty.easy: DifficultyConfig(
    label: 'MUDAH',
    color: Color(0xFF10B981),
    borderColor: Color(0xFFA7F3D0),
    lives: 6,
    enemySpeedMult: 0.8,
    bossHpMult: 0.75,
    bossSpeedMult: 0.8,
    bossFireInterval: 2.5,
  ),
  Difficulty.medium: DifficultyConfig(
    label: 'SEDANG',
    color: Color(0xFFF59E0B),
    borderColor: Color(0xFFFDE68A),
    lives: 4,
    enemySpeedMult: 1.0,
    bossHpMult: 1.0,
    bossSpeedMult: 1.0,
    bossFireInterval: 1.9,
  ),
  Difficulty.hard: DifficultyConfig(
    label: 'SULIT',
    color: Color(0xFFF43F5E),
    borderColor: Color(0xFFFECDD3),
    lives: 3,
    enemySpeedMult: 1.3,
    bossHpMult: 1.4,
    bossSpeedMult: 1.3,
    bossFireInterval: 1.35,
  ),
};

class WorldTheme {
  final String name;
  final IconData icon;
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

const List<WorldTheme> kWorldThemes = [
  WorldTheme(
    name: 'Lembah Ceria',
    icon: Icons.park_rounded,
    skyTop: Color(0xFF38BDF8),
    skyBottom: Color(0xFFBAE6FD),
    hillColor: Color(0xFF4ADE80),
  ),
  WorldTheme(
    name: 'Hutan Lumut',
    icon: Icons.forest_rounded,
    skyTop: Color(0xFF0284C7),
    skyBottom: Color(0xFFA7F3D0),
    hillColor: Color(0xFF16A34A),
  ),
  WorldTheme(
    name: 'Ngarai Senja',
    icon: Icons.landscape_rounded,
    skyTop: Color(0xFF0369A1),
    skyBottom: Color(0xFFFDE68A),
    hillColor: Color(0xFF65A30D),
  ),
  WorldTheme(
    name: 'Gunung Api',
    icon: Icons.volcano_rounded,
    skyTop: Color(0xFF312E81),
    skyBottom: Color(0xFFFB923C),
    hillColor: Color(0xFF991B1B),
  ),
  WorldTheme(
    name: 'Kastil Naga',
    icon: Icons.castle_rounded,
    skyTop: Color(0xFF0F172A),
    skyBottom: Color(0xFFDC2626),
    hillColor: Color(0xFF7F1D1D),
  ),
];

class MissionRequirement {
  final String type;
  final int requiredCount;
  const MissionRequirement(this.type, this.requiredCount);
}

class LevelConfig {
  final int num;
  final double width;
  final double gateX;
  final WorldTheme theme;
  final String bossType;
  final bool isFinalBoss;
  final List<MissionRequirement> mission;

  const LevelConfig({
    required this.num,
    required this.width,
    required this.gateX,
    required this.theme,
    required this.bossType,
    required this.isFinalBoss,
    required this.mission,
  });
}

class GameBlock {
  String type; // tanah, platform, langit_gua, kotak
  double x, y, w, h;
  String? drop;
  GameBlock({
    required this.type,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.drop,
  });
}

class GameHazard {
  String type; // jebakan, api, batu
  double x, y, w, h;
  GameHazard({
    required this.type,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
  });
}

class GameItem {
  String type; // koin, permata, bintang, kunci, nyawa, jamur, senjata_api, perisai
  double x, y, w, h;
  GameItem({
    required this.type,
    required this.x,
    required this.y,
    this.w = 28,
    this.h = 28,
  });
}

class GameEnemy {
  String type;
  bool isFinalBoss;
  double x, y, w, h;
  double vx;
  double minX, maxX;
  double baseY;
  int hp;
  int maxHp;
  int facing;
  double hitFlash;
  double actionTimer;

  GameEnemy({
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
}

class GameProjectile {
  String owner; // player, boss
  double x, y, w, h;
  double vx, vy;
  double life;
  int dmg;

  GameProjectile({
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
}

class GameParticle {
  double x, y, vx, vy, r, life, maxLife;
  Color color;
  bool isStar;
  GameParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.r,
    required this.color,
    required this.life,
    required this.maxLife,
    this.isStar = false,
  });
}

class ShockwaveEffect {
  double x, y, radius, maxRadius, life, maxLife;
  Color color;
  ShockwaveEffect({
    required this.x,
    required this.y,
    required this.maxRadius,
    required this.color,
    this.life = 0.35,
  })  : radius = 8,
        maxLife = 0.35;
}

class FloatingEffectText {
  double x, y, vy, life, maxLife;
  String text;
  Color color;
  FloatingEffectText({
    required this.x,
    required this.y,
    required this.text,
    required this.color,
    this.life = 0.85,
  })  : vy = -45.0,
        maxLife = 0.85;
}

class WorldZone {
  final bool isUnderground;
  final double width;
  final List<GameBlock> solids = [];
  final List<GameHazard> hazards = [];
  final List<GameItem> items = [];
  final List<GameEnemy> enemies = [];
  Rect? exitPortal;
  double surfaceReturnX = 0;

  WorldZone({required this.isUnderground, required this.width});
}

class LevelData {
  final WorldZone surface;
  final WorldZone underground;
  final Rect portalIn;
  Rect checkpoint;
  bool checkpointActivated = false;
  Rect gate;
  bool gateUnlocked = false;

  LevelData({
    required this.surface,
    required this.underground,
    required this.portalIn,
    required this.checkpoint,
    required this.gate,
  });
}

class PlayerState {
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
  String pose = 'diam';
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
  final Set<GameEnemy> attackHitSet = {};
  double shootCooldown = 0;
  double shootFlashTimer = 0;
  double landDustTimer = 0;
  double portalCooldown = 0;
  double stepSoundTimer = 0;
}

enum GameState { menu, playing, paused, levelClear, victory, gameOver }

// ============================================================================
// SCREEN UTAMA GAME & LOGIKA ENGINE
// ============================================================================
class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const int totalLevels = 50;
  static const double worldViewH = 540.0;

  late Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  double _globalTime = 0;
  double _screenShake = 0;
  double _cameraX = 0;
  double _lastViewW = 960;

  GameState _gameState = GameState.menu;
  Difficulty _difficulty = Difficulty.easy;
  int _unlockedMaxLevel = 1;
  int _selectedMenuLevel = 1;
  int _currentLevelNum = 1;

  final RetroAudioEngine _audio = RetroAudioEngine();

  late LevelConfig _levelCfg;
  late LevelData _levelData;
  late WorldZone _activeZone;
  final PlayerState _player = PlayerState();
  final Map<String, int> _missionProgress = {};
  final List<GameProjectile> _projectiles = [];
  final List<GameParticle> _particles = [];
  final List<ShockwaveEffect> _shockwaves = [];
  final List<FloatingEffectText> _floatingTexts = [];

  // Input Controls
  bool _keyLeft = false;
  bool _keyRight = false;
  bool _keyDown = false;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _audio.init();
    _levelCfg = _getLevelConfig(1);
    _loadLevel(1, keepGear: false);
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _audio.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      // Hentikan ticker, musik & reset input saat aplikasi di-minimize / layar mati
      _keyLeft = false;
      _keyRight = false;
      _keyDown = false;
      if (_ticker.isActive) {
        _ticker.stop();
      }
      _audio.stopBgm();
      if (_gameState == GameState.playing) {
        setState(() => _gameState = GameState.paused);
      }
    } else if (state == AppLifecycleState.resumed) {
      // Kembalikan mode layar penuh landscape & nyalakan ulang ticker dengan delta waktu bersih
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      _lastElapsed = Duration.zero;
      if (!_ticker.isActive) {
        _ticker.start();
      }
      if (_gameState == GameState.playing) {
        _audio.startBgm();
      }
    }
  }

  LevelConfig _getLevelConfig(int levelNum) {
    final int themeIdx = math.min(4, (levelNum - 1) ~/ 10);
    final WorldTheme theme = kWorldThemes[themeIdx];
    final bool isFinalBoss = levelNum == totalLevels;

    final double gateX = 5600.0 + levelNum * 55.0;
    final double arenaW = isFinalBoss ? 1150.0 : 960.0;
    final double width = gateX + arenaW;

    String bossType = 'boss_slime';
    if (isFinalBoss || levelNum % 5 == 0 || levelNum > 40) {
      bossType = 'boss_naga';
    } else if (levelNum % 3 == 0 || levelNum > 25) {
      bossType = 'boss_orc';
    }

    final int koinReq = 12 + (levelNum * 0.45).floor();
    final String gemType = levelNum % 2 == 1 ? 'permata' : 'bintang';
    final int gemReq = 2 + (levelNum ~/ 15);

    return LevelConfig(
      num: levelNum,
      width: width,
      gateX: gateX,
      theme: theme,
      bossType: bossType,
      isFinalBoss: isFinalBoss,
      mission: [
        MissionRequirement('koin', koinReq),
        MissionRequirement(gemType, gemReq),
        const MissionRequirement('kunci', 1),
      ],
    );
  }

  LevelData _buildLevelWorld(LevelConfig cfg, DifficultyConfig diff) {
    final double spd = diff.enemySpeedMult * (1.0 + cfg.num * 0.008);
    final String gemType = cfg.mission[1].type;

    final WorldZone surface = WorldZone(isUnderground: false, width: cfg.width);
    double curX = 0;
    int segIndex = 0;
    final double portalInX = (cfg.gateX * 0.34).floorToDouble();
    final double portalOutSurfaceX = (cfg.gateX * 0.66).floorToDouble();
    final double checkpointX = (cfg.gateX * 0.52).floorToDouble();

    while (curX < cfg.width) {
      final double remaining = cfg.width - curX;
      final bool nearGateOrArena = curX >= cfg.gateX - 350;
      final bool nearPortal = (curX - portalInX).abs() < 260 ||
          (curX - portalOutSurfaceX).abs() < 260;

      final double segLen = nearGateOrArena
          ? remaining
          : math.min(remaining, 640.0 + ((segIndex * 193) % 380));

      for (double tx = curX; tx < curX + segLen; tx += 64) {
        surface.solids.add(GameBlock(type: 'tanah', x: tx, y: 460, w: 64, h: 80));
      }

      if (!nearGateOrArena && segLen >= 420) {
        final double midX = curX + (segLen * 0.45).floorToDouble();
        final int pattern = (cfg.num + segIndex) % 4;

        if (pattern == 0) {
          surface.solids.add(GameBlock(type: 'platform', x: midX - 110, y: 345, w: 130, h: 26));
          surface.solids.add(GameBlock(
            type: 'kotak',
            x: midX - 67,
            y: 301,
            w: 44,
            h: 44,
            drop: segIndex % 2 == 0 ? 'senjata_api' : 'perisai',
          ));
          surface.solids.add(GameBlock(type: 'platform', x: midX + 70, y: 260, w: 130, h: 26));
          surface.items.add(GameItem(type: gemType, x: midX + 120, y: 215, w: 30, h: 30));
        } else if (pattern == 1) {
          surface.solids.add(GameBlock(type: 'langit_gua', x: midX - 70, y: 310, w: 180, h: 102));
          surface.items.add(GameItem(type: 'koin', x: midX - 30, y: 424));
          surface.items.add(GameItem(type: 'koin', x: midX + 15, y: 424));
          surface.items.add(GameItem(type: 'koin', x: midX + 60, y: 424));
        } else if (pattern == 2) {
          if (!nearPortal) {
            surface.hazards.add(GameHazard(
              type: segIndex % 2 == 0 ? 'jebakan' : 'api',
              x: midX,
              y: 432,
              w: 46,
              h: 28,
            ));
          }
          surface.solids.add(GameBlock(type: 'platform', x: midX - 30, y: 325, w: 140, h: 26));
          surface.solids.add(GameBlock(
            type: 'kotak',
            x: midX + 18,
            y: 281,
            w: 44,
            h: 44,
            drop: segIndex % 3 == 0 ? 'jamur' : 'koin',
          ));
        } else {
          surface.solids.add(GameBlock(type: 'kotak', x: midX - 44, y: 416, w: 44, h: 44, drop: 'koin'));
          surface.solids.add(GameBlock(type: 'kotak', x: midX, y: 416, w: 44, h: 44, drop: 'perisai'));
          surface.items.add(GameItem(type: 'koin', x: midX - 90, y: 416));
          surface.items.add(GameItem(type: 'koin', x: midX + 60, y: 416));
        }

        if (!nearPortal) {
          final int enemyRoll = (cfg.num + segIndex) % 5;
          final double eMin = curX + 60;
          final double eMax = curX + segLen - 80;
          if (enemyRoll == 0) {
            surface.enemies.add(GameEnemy(type: 'slime', x: midX + 80, y: 424, w: 38, h: 36, vx: -1.6 * spd, minX: eMin, maxX: eMax, hp: 1));
          } else if (enemyRoll == 1) {
            surface.enemies.add(GameEnemy(type: 'kurakura', x: midX + 80, y: 420, w: 42, h: 40, vx: -1.5 * spd, minX: eMin, maxX: eMax, hp: 2));
          } else if (enemyRoll == 2) {
            surface.enemies.add(GameEnemy(type: 'kepiting', x: midX + 80, y: 424, w: 42, h: 36, vx: 2.1 * spd, minX: eMin, maxX: eMax, hp: 2, facing: 1));
          } else if (enemyRoll == 3) {
            surface.enemies.add(GameEnemy(type: 'kelelawar', x: midX + 80, y: 375, w: 42, h: 32, vx: -2.2 * spd, minX: eMin, maxX: eMax, baseY: 375, hp: 1));
          } else {
            surface.enemies.add(GameEnemy(type: 'monster', x: midX + 80, y: 396, w: 46, h: 64, vx: -1.6 * spd, minX: eMin, maxX: eMax, hp: 3));
          }
        }
      }

      curX += segLen;
      if (!nearGateOrArena && curX < cfg.width) {
        final double gapW = 115.0 + (segIndex % 2) * 25.0;
        surface.solids.add(GameBlock(type: 'platform', x: curX + 12, y: 375, w: gapW - 24, h: 24));
        curX += gapW;
      }
      segIndex++;
    }

    final double arenaStart = cfg.gateX + 160;
    surface.solids.add(GameBlock(type: 'platform', x: arenaStart + 80, y: 340, w: 150, h: 26));
    surface.solids.add(GameBlock(type: 'platform', x: arenaStart + 360, y: 265, w: 160, h: 26));
    surface.solids.add(GameBlock(type: 'platform', x: arenaStart + 650, y: 340, w: 150, h: 26));

    final int baseBossHp = 12 + (cfg.num * 0.75).floor() + (cfg.isFinalBoss ? 25 : 0);
    final int bossHp = (baseBossHp * diff.bossHpMult).round();
    double bossW = 94, bossH = 94;
    if (cfg.bossType == 'boss_orc') {
      bossW = 84;
      bossH = 118;
    } else if (cfg.bossType == 'boss_naga') {
      bossW = cfg.isFinalBoss ? 134 : 110;
      bossH = cfg.isFinalBoss ? 156 : 130;
    }

    surface.enemies.add(GameEnemy(
      type: cfg.bossType,
      isFinalBoss: cfg.isFinalBoss,
      x: cfg.width - 240,
      y: 460 - bossH,
      w: bossW,
      h: bossH,
      vx: -(2.2 + cfg.num * 0.025) * diff.bossSpeedMult,
      minX: cfg.gateX + 120,
      maxX: cfg.width - 150,
      hp: bossHp,
    ));

    // --- DUNIA BAWAH TANAH ---
    const double ugWidth = 2300;
    final WorldZone underground = WorldZone(isUnderground: true, width: ugWidth)
      ..exitPortal = const Rect.fromLTWH(ugWidth - 190, 120, 68, 90)
      ..surfaceReturnX = portalOutSurfaceX + 18;

    for (double x = 0; x < ugWidth; x += 64) {
      underground.solids.add(GameBlock(type: 'tanah', x: x, y: 460, w: 64, h: 80));
      underground.solids.add(GameBlock(type: 'langit_gua', x: x, y: 0, w: 64, h: 48));
    }

    underground.solids.add(GameBlock(type: 'langit_gua', x: 340, y: 48, w: 260, h: 364));
    for (double kx = 365; kx <= 560; kx += 45) {
      underground.items.add(GameItem(type: 'koin', x: kx, y: 424));
    }

    underground.solids.add(GameBlock(type: 'platform', x: 740, y: 345, w: 160, h: 26));
    underground.solids.add(GameBlock(type: 'kotak', x: 798, y: 301, w: 44, h: 44, drop: 'senjata_api'));

    underground.solids.add(GameBlock(type: 'platform', x: 1000, y: 255, w: 180, h: 26));
    underground.solids.add(GameBlock(type: 'kotak', x: 1068, y: 211, w: 44, h: 44, drop: 'kunci'));
    underground.items.add(GameItem(type: gemType, x: 1015, y: 210, w: 30, h: 30));
    underground.items.add(GameItem(type: 'nyawa', x: 1135, y: 210));

    underground.solids.add(GameBlock(type: 'langit_gua', x: 1320, y: 48, w: 240, h: 364));
    for (double kx = 1345; kx <= 1520; kx += 45) {
      underground.items.add(GameItem(type: 'koin', x: kx, y: 424));
    }
    underground.solids.add(GameBlock(type: 'platform', x: 1680, y: 335, w: 160, h: 26));
    underground.solids.add(GameBlock(type: 'kotak', x: 1738, y: 291, w: 44, h: 44, drop: 'perisai'));

    underground.enemies.add(GameEnemy(type: 'kelelawar', x: 860, y: 390, w: 42, h: 32, vx: -2.3 * spd, minX: 660, maxX: 1180, baseY: 390, hp: 2));
    underground.enemies.add(GameEnemy(type: 'slime', x: 1740, y: 424, w: 38, h: 36, vx: -1.8 * spd, minX: 1600, maxX: 1960, hp: 2));

    return LevelData(
      surface: surface,
      underground: underground,
      portalIn: Rect.fromLTWH(portalInX, 404, 68, 56),
      checkpoint: Rect.fromLTWH(checkpointX, 392, 48, 68),
      gate: Rect.fromLTWH(cfg.gateX, 340, 92, 120),
    );
  }

  void _initPlayer({required bool keepGear}) {
    final diff = kDifficultyConfigs[_difficulty]!;
    final int prevLives = keepGear ? math.max(diff.lives, _player.lives) : diff.lives;
    final int prevWeapon = keepGear ? _player.weaponLevel : 1;
    final int prevShield = keepGear ? _player.shieldCharges : 0;
    final bool prevSuper = keepGear ? _player.isSuper : false;

    _player
      ..x = 70
      ..y = 340
      ..w = 38
      ..h = 56
      ..isCrouching = false
      ..vx = 0
      ..vy = 0
      ..facing = 1
      ..onGround = false
      ..jumpsLeft = 2
      ..pose = 'diam'
      ..animTime = 0
      ..lives = prevLives
      ..maxLives = diff.lives
      ..isSuper = prevSuper
      ..weaponLevel = prevWeapon
      ..shieldCharges = prevShield
      ..shieldActiveTimer = 0
      ..invulnTimer = 0
      ..attackTimer = 0
      ..attackHitSet.clear()
      ..shootCooldown = 0
      ..shootFlashTimer = 0
      ..landDustTimer = 0
      ..portalCooldown = 0
      ..stepSoundTimer = 0;
  }

  void _loadLevel(int levelNum, {required bool keepGear}) {
    _currentLevelNum = levelNum.clamp(1, totalLevels);
    _levelCfg = _getLevelConfig(_currentLevelNum);
    final diff = kDifficultyConfigs[_difficulty]!;

    _levelData = _buildLevelWorld(_levelCfg, diff);
    _activeZone = _levelData.surface;

    _missionProgress.clear();
    for (final m in _levelCfg.mission) {
      _missionProgress[m.type] = 0;
    }

    _projectiles.clear();
    _particles.clear();
    _shockwaves.clear();
    _floatingTexts.clear();
    _cameraX = 0;
    _initPlayer(keepGear: keepGear);
  }

  bool _overlapRects(double ax, double ay, double aw, double ah, double bx, double by, double bw, double bh) {
    return ax < bx + bw && ax + aw > bx && ay < by + bh && ay + ah > by;
  }

  void _spawnParticles(double x, double y, Color color, int count, double speed, {bool isStar = false}) {
    final rng = math.Random();
    for (int i = 0; i < count; i++) {
      final angle = rng.nextDouble() * math.pi * 2;
      final spd = (0.4 + rng.nextDouble() * 0.8) * speed;
      _particles.add(GameParticle(
        x: x,
        y: y,
        vx: math.cos(angle) * spd,
        vy: math.sin(angle) * spd - 1.2,
        r: isStar ? (3.5 + rng.nextDouble() * 3) : (2.5 + rng.nextDouble() * 3),
        color: color,
        life: 0.35 + rng.nextDouble() * 0.35,
        maxLife: 0.7,
        isStar: isStar,
      ));
    }
  }

  void _spawnShockwave(double x, double y, double maxRadius, Color color) {
    _shockwaves.add(ShockwaveEffect(x: x, y: y, maxRadius: maxRadius, color: color));
  }

  void _spawnFloatingText(double x, double y, String text, Color color) {
    _floatingTexts.add(FloatingEffectText(x: x, y: y, text: text, color: color));
  }

  void _checkMissionComplete() {
    final allDone = _levelCfg.mission.every(
      (m) => (_missionProgress[m.type] ?? 0) >= m.requiredCount,
    );
    if (allDone && !_levelData.gateUnlocked) {
      _levelData.gateUnlocked = true;
      _audio.playSfx('gem');
      if (!_activeZone.isUnderground) {
        _spawnParticles(_levelData.gate.left + 46, _levelData.gate.top + 60, const Color(0xFF4ADE80), 22, 4.5, isStar: true);
        _spawnShockwave(_levelData.gate.left + 46, _levelData.gate.top + 60, 85, const Color(0xFF4ADE80));
        _spawnFloatingText(_levelData.gate.left + 46, _levelData.gate.top - 10, 'OPEN!', const Color(0xFF4ADE80));
      }
    }
  }

  void _switchWorldZone(bool toUnderground) {
    _player.portalCooldown = 0.7;
    _projectiles.clear();
    _particles.clear();
    _shockwaves.clear();
    _audio.playSfx('portal');

    if (toUnderground) {
      _activeZone = _levelData.underground;
      _player.x = 90;
      _player.y = 350;
      _player.vx = 0;
      _player.vy = 0;
      _cameraX = 0;
      _spawnParticles(_player.x + 19, _player.y + 28, const Color(0xFF38BDF8), 18, 4, isStar: true);
      _spawnShockwave(_player.x + 19, _player.y + 28, 65, const Color(0xFF38BDF8));
    } else {
      _activeZone = _levelData.surface;
      _player.x = _levelData.underground.surfaceReturnX;
      _player.y = 320;
      _player.vx = 0;
      _player.vy = -6;
      _cameraX = math.max(0, _player.x - _lastViewW * 0.32);
      _spawnParticles(_player.x + 19, _player.y + 28, const Color(0xFF4ADE80), 18, 4, isStar: true);
      _spawnShockwave(_player.x + 19, _player.y + 28, 65, const Color(0xFF4ADE80));
    }
  }

  // ==========================================================================
  // AKSI TOMBOL PEMAIN
  // ==========================================================================
  void _onJumpPressed() {
    if (_gameState != GameState.playing) return;
    if (_player.isCrouching) {
      final blocked = _activeZone.solids.any((s) => _overlapRects(
          _player.x + 2, _player.y - (_player.standH - _player.crouchH), _player.w - 4, _player.standH,
          s.x, s.y, s.w, s.h));
      if (!blocked) {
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
        _audio.playSfx('jump');
        _spawnParticles(_player.x + _player.w / 2, _player.y + _player.h, const Color(0xFFE2E8F0), 6, 2);
      } else if (_player.jumpsLeft > 0) {
        _player.vy = -11.4;
        _player.jumpsLeft = 0;
        _player.pose = 'lompat_ganda';
        _audio.playSfx('double_jump');
        _spawnParticles(_player.x + _player.w / 2, _player.y + _player.h, const Color(0xFF38BDF8), 12, 3.2, isStar: true);
        _spawnShockwave(_player.x + _player.w / 2, _player.y + _player.h, 46, const Color(0xFF38BDF8));
      }
    }
  }

  void _onAttackPressed() {
    if (_gameState != GameState.playing) return;
    if (_player.attackTimer <= 0) {
      _player.attackTimer = _player.attackDuration;
      _player.attackHitSet.clear();
      _audio.playSfx('slash');
      _spawnParticles(
        _player.x + _player.w / 2 + _player.facing * 24,
        _player.y + _player.h * 0.45,
        const Color(0xFF38BDF8),
        7,
        3.0,
        isStar: true,
      );
    }
  }

  void _onShootPressed() {
    if (_gameState != GameState.playing) return;
    if (_player.shootCooldown <= 0) {
      _player.shootCooldown = _player.weaponLevel >= 2 ? 0.22 : 0.30;
      _player.shootFlashTimer = 0.14;
      _audio.playSfx(_player.weaponLevel >= 2 ? 'triple_shoot' : 'shoot');
      final double spawnX = _player.facing == 1 ? _player.x + _player.w + 4 : _player.x - 18;
      final double spawnY = _player.y + _player.h * 0.44;
      _spawnParticles(spawnX, spawnY + 6, const Color(0xFFFACC15), 5, 2.5);

      if (_player.weaponLevel >= 2) {
        for (final vy in [-1.6, 0.0, 1.6]) {
          _projectiles.add(GameProjectile(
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
        _projectiles.add(GameProjectile(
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

  void _onShieldPressed() {
    if (_gameState != GameState.playing) return;
    if (_player.shieldCharges > 0 && _player.shieldActiveTimer <= 0) {
      _player.shieldCharges -= 1;
      _player.shieldActiveTimer = 5.0;
      _audio.playSfx('shield');
      _spawnParticles(_player.x + _player.w / 2, _player.y + _player.h / 2, const Color(0xFF38BDF8), 16, 3.8, isStar: true);
      _spawnShockwave(_player.x + _player.w / 2, _player.y + _player.h / 2, 68, const Color(0xFF38BDF8));
      _spawnFloatingText(_player.x + _player.w / 2, _player.y - 10, 'SHIELD!', const Color(0xFF38BDF8));
    }
  }

  // ==========================================================================
  // GAME LOOP UPDATE & AUTO-PAUSE LIFECYCLE ANDROID 12+
  // ==========================================================================
  void _pauseGameSafely() {
    _keyLeft = false;
    _keyRight = false;
    _keyDown = false;
    _lastElapsed = Duration.zero;
    if (_ticker.isActive) {
      _ticker.stop();
    }
    _audio.stopAll();
    if (_gameState == GameState.playing) {
      setState(() => _gameState = GameState.paused);
    }
  }

  void _resumeTickerSafely() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _lastElapsed = Duration.zero;
    if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _pauseGameSafely();
    } else {
      _resumeTickerSafely();
    }
  }

  void _onTick(Duration elapsed) {
    if (!mounted) return;
    if (_lastElapsed == Duration.zero) {
      _lastElapsed = elapsed;
      return;
    }
    final double rawDt = (elapsed - _lastElapsed).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;
    // Abaikan lonjakan frame saat kembali dari background agar tidak lag/freeze
    if (rawDt > 0.25) return;
    final double dt = math.min(0.033, math.max(0.001, rawDt));

    _globalTime += dt;
    if (_screenShake > 0) _screenShake = math.max(0, _screenShake - dt * 28);

    if (_gameState == GameState.playing) {
      _updatePlaying(dt);
    }
    setState(() {});
  }

  void _updatePlaying(double dt) {
    final diff = kDifficultyConfigs[_difficulty]!;

    if (_player.invulnTimer > 0) _player.invulnTimer -= dt;
    if (_player.shieldActiveTimer > 0) _player.shieldActiveTimer -= dt;
    if (_player.shootCooldown > 0) _player.shootCooldown -= dt;
    if (_player.shootFlashTimer > 0) _player.shootFlashTimer -= dt;
    if (_player.landDustTimer > 0) _player.landDustTimer -= dt;
    if (_player.portalCooldown > 0) _player.portalCooldown -= dt;
    if (_player.stepSoundTimer > 0) _player.stepSoundTimer -= dt;
    if (_player.attackTimer > 0) {
      _player.attackTimer -= dt;
      if (_player.attackTimer <= 0) _player.attackHitSet.clear();
    }

    // Merunduk (Crouch / Turun)
    final bool wantsCrouch = _keyDown && _player.onGround;
    if (wantsCrouch && !_player.isCrouching) {
      _player.isCrouching = true;
      _player.y += (_player.standH - _player.crouchH);
      _player.h = _player.crouchH;
      _audio.playSfx('crouch');
      _spawnParticles(_player.x + _player.w / 2, _player.y + _player.h, const Color(0xFFE2E8F0), 4, 1.5);
    } else if (!wantsCrouch && _player.isCrouching) {
      final blockedAbove = _activeZone.solids.any((s) => _overlapRects(
          _player.x + 2, _player.y - (_player.standH - _player.crouchH), _player.w - 4, _player.standH,
          s.x, s.y, s.w, s.h));
      if (!blockedAbove) {
        _player.y -= (_player.standH - _player.crouchH);
        _player.h = _player.standH;
        _player.isCrouching = false;
      }
    }

    // Gerak Horizontal (Halus & responsif tanpa efek licin berlebih)
    final double targetVx = _keyLeft
        ? -(_player.isCrouching ? 2.8 : 5.4)
        : _keyRight
            ? (_player.isCrouching ? 2.8 : 5.4)
            : 0.0;

    if (_keyLeft) {
      _player.facing = -1;
    } else if (_keyRight) {
      _player.facing = 1;
    }

    final double accel = (targetVx != 0) ? 0.35 : 0.48;
    _player.vx += (targetVx - _player.vx) * accel;
    if (_player.vx.abs() < 0.08 && targetVx == 0) {
      _player.vx = 0;
    }

    // Efek suara langkah kaki saat berlari/berjalan di tanah
    if (_player.onGround && _player.vx.abs() > 1.8 && _player.stepSoundTimer <= 0) {
      _player.stepSoundTimer = _player.vx.abs() > 3.8 ? 0.22 : 0.30;
      _audio.playSfx('step');
    }

    // Masuk / Keluar Dunia Bawah Tanah melalui Pipa
    if (_player.portalCooldown <= 0) {
      if (!_activeZone.isUnderground &&
          _keyDown &&
          _overlapRects(_player.x, _player.y, _player.w, _player.h,
              _levelData.portalIn.left, _levelData.portalIn.top - 16, _levelData.portalIn.width, _levelData.portalIn.height + 16)) {
        _switchWorldZone(true);
        return;
      } else if (_activeZone.isUnderground &&
          _activeZone.exitPortal != null &&
          _overlapRects(_player.x, _player.y, _player.w, _player.h,
              _activeZone.exitPortal!.left, _activeZone.exitPortal!.top, _activeZone.exitPortal!.width, _activeZone.exitPortal!.height)) {
        _switchWorldZone(false);
        return;
      }
    }

    // Checkpoint Bendera
    if (!_activeZone.isUnderground &&
        !_levelData.checkpointActivated &&
        _overlapRects(_player.x, _player.y, _player.w, _player.h,
            _levelData.checkpoint.left, _levelData.checkpoint.top, _levelData.checkpoint.width, _levelData.checkpoint.height)) {
      _levelData.checkpointActivated = true;
      _audio.playSfx('gem');
      _spawnParticles(_levelData.checkpoint.left + 24, _levelData.checkpoint.top + 20, const Color(0xFF4ADE80), 16, 3.5, isStar: true);
      _spawnShockwave(_levelData.checkpoint.left + 24, _levelData.checkpoint.top + 20, 60, const Color(0xFF4ADE80));
      _spawnFloatingText(_levelData.checkpoint.left + 24, _levelData.checkpoint.top - 10, 'SAVE!', const Color(0xFF4ADE80));
    }

    // Gravitasi & Kolisi Solid
    final bool wasGround = _player.onGround;
    _player.vy = math.min(15.0, _player.vy + 0.62);

    _player.x += _player.vx;
    if (_player.x < 0) _player.x = 0;
    if (_player.x + _player.w > _activeZone.width) {
      _player.x = _activeZone.width - _player.w;
    }

    // Gerbang Boss Terkunci
    if (!_activeZone.isUnderground &&
        !_levelData.gateUnlocked &&
        _overlapRects(_player.x, _player.y, _player.w, _player.h,
            _levelData.gate.left, _levelData.gate.top, _levelData.gate.width, _levelData.gate.height)) {
      if (_player.vx > 0) _player.x = _levelData.gate.left - _player.w;
    }

    for (final s in _activeZone.solids) {
      if (_overlapRects(_player.x, _player.y, _player.w, _player.h, s.x, s.y, s.w, s.h)) {
        if (_player.vx > 0) _player.x = s.x - _player.w;
        else if (_player.vx < 0) _player.x = s.x + s.w;
      }
    }

    _player.y += _player.vy;
    _player.onGround = false;

    for (int i = _activeZone.solids.length - 1; i >= 0; i--) {
      final s = _activeZone.solids[i];
      if (_overlapRects(_player.x, _player.y, _player.w, _player.h, s.x, s.y, s.w, s.h)) {
        if (_player.vy > 0) {
          if (s.type == 'kotak' && _player.vy > 7.5) {
            _player.vy = -8.5;
            _breakCrate(i);
          } else {
            _player.y = s.y - _player.h;
            if (!wasGround && _player.vy > 3.5) {
              _player.landDustTimer = 0.16;
              _audio.playSfx('land');
              _spawnParticles(_player.x + _player.w / 2, _player.y + _player.h, const Color(0xFFF1F5F9), 6, 2.2);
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

    // Jatuh ke Jurang
    if (_player.y > worldViewH + 50) {
      _damagePlayer(1, ignoreShield: true);
      if (_player.lives > 0) {
        final double safeX = (!_activeZone.isUnderground &&
                _levelData.checkpointActivated &&
                _cameraX > _levelData.checkpoint.left - 100)
            ? _levelData.checkpoint.left
            : math.max(70, _cameraX + 60);
        _player.x = safeX;
        _player.y = 120;
        _player.vx = 0;
        _player.vy = 0;
      }
    }

    // Pose Animasi Karakter
    _player.animTime += dt;
    if (_player.invulnTimer > 0.75) {
      _player.pose = 'kena_hit';
    } else if (_player.attackTimer > 0) {
      _player.pose = 'serang';
    } else if (_player.shootFlashTimer > 0) {
      _player.pose = 'tembak';
    } else if (_player.isCrouching) {
      _player.pose = 'turun';
    } else if (!_player.onGround) {
      _player.pose = _player.jumpsLeft == 0 ? 'lompat_ganda' : 'melompat';
    } else if (_player.landDustTimer > 0) {
      _player.pose = 'turun';
    } else if (_player.vx.abs() > 3.6) {
      _player.pose = 'lari';
    } else if (_player.vx.abs() > 0.3) {
      _player.pose = 'jalan';
    } else {
      _player.pose = 'diam';
    }

    // Hitbox Serang Tebasan Biru
    if (_player.attackTimer > 0) {
      final double range = _player.weaponLevel >= 2 ? 58 : 48;
      final double sx = _player.facing == 1 ? _player.x + _player.w - 4 : _player.x - range + 4;
      final double sy = _player.y - 6;
      final double sh = _player.h + 10;

      for (int i = _activeZone.solids.length - 1; i >= 0; i--) {
        final s = _activeZone.solids[i];
        if (s.type == 'kotak' && _overlapRects(sx, sy, range, sh, s.x, s.y, s.w, s.h)) {
          _breakCrate(i);
        }
      }
      for (int i = _activeZone.enemies.length - 1; i >= 0; i--) {
        final e = _activeZone.enemies[i];
        if (!_player.attackHitSet.contains(e) && _overlapRects(sx, sy, range, sh, e.x, e.y, e.w, e.h)) {
          _player.attackHitSet.add(e);
          _damageEnemy(i, (_player.isSuper ? 3 : 2) + (_player.weaponLevel - 1));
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
        final s = _activeZone.solids[si];
        if (_overlapRects(pr.x, pr.y, pr.w, pr.h, s.x, s.y, s.w, s.h)) {
          if (pr.owner == 'player' && s.type == 'kotak') _breakCrate(si);
          _spawnParticles(pr.x, pr.y, const Color(0xFFFB923C), 6, 2.8);
          _spawnShockwave(pr.x, pr.y, 28, const Color(0xFFF97316));
          remove = true;
          break;
        }
      }

      if (!remove && pr.owner == 'player') {
        for (int ei = _activeZone.enemies.length - 1; ei >= 0; ei--) {
          final e = _activeZone.enemies[ei];
          if (_overlapRects(pr.x, pr.y, pr.w, pr.h, e.x, e.y, e.w, e.h)) {
            _damageEnemy(ei, pr.dmg);
            _spawnParticles(pr.x, pr.y, const Color(0xFFFACC15), 8, 3.2, isStar: true);
            _spawnShockwave(pr.x, pr.y, 34, const Color(0xFFFACC15));
            remove = true;
            break;
          }
        }
      } else if (!remove && pr.owner == 'boss') {
        if (_overlapRects(pr.x, pr.y, pr.w, pr.h, _player.x, _player.y, _player.w, _player.h)) {
          if (_player.shieldActiveTimer > 0) {
            pr.owner = 'player';
            pr.vx = -pr.vx * 1.3;
            pr.dmg = 3;
            _audio.playSfx('reflect');
            _spawnShockwave(pr.x, pr.y, 42, const Color(0xFF38BDF8));
            _spawnFloatingText(pr.x, pr.y - 10, 'REFLECT!', const Color(0xFF38BDF8));
          } else {
            _damagePlayer(1);
            remove = true;
          }
        }
      }

      if (remove) _projectiles.removeAt(i);
    }

    // Item Koleksi & Upgrade
    for (int i = _activeZone.items.length - 1; i >= 0; i--) {
      final it = _activeZone.items[i];
      if (!_overlapRects(_player.x, _player.y, _player.w, _player.h, it.x, it.y, it.w, it.h)) continue;

      if (it.type == 'koin' || it.type == 'permata' || it.type == 'bintang' || it.type == 'kunci') {
        _missionProgress[it.type] = (_missionProgress[it.type] ?? 0) + 1;
        _audio.playSfx(it.type == 'koin' ? 'coin' : 'gem');
        _spawnParticles(it.x + 14, it.y + 14, const Color(0xFFFACC15), 10, 3.0, isStar: true);
        _spawnShockwave(it.x + 14, it.y + 14, 38, const Color(0xFFFACC15));
        _spawnFloatingText(it.x + 14, it.y, '+1', const Color(0xFFFDE047));
        _checkMissionComplete();
      } else if (it.type == 'nyawa') {
        _player.lives = math.min(_player.maxLives, _player.lives + 1);
        _audio.playSfx('gem');
        _spawnParticles(it.x + 14, it.y + 14, const Color(0xFFEF4444), 12, 3.2, isStar: true);
        _spawnFloatingText(it.x + 14, it.y, '+1 HP', const Color(0xFFEF4444));
      } else if (it.type == 'jamur') {
        _player.isSuper = true;
        _audio.playSfx('powerup');
        _spawnParticles(it.x + 14, it.y + 14, const Color(0xFFEF4444), 14, 3.5, isStar: true);
        _spawnShockwave(it.x + 14, it.y + 14, 54, const Color(0xFFEF4444));
        _spawnFloatingText(it.x + 14, it.y, 'POWER UP!', const Color(0xFFFACC15));
      } else if (it.type == 'senjata_api') {
        _player.weaponLevel = math.min(3, _player.weaponLevel + 1);
        _audio.playSfx('powerup');
        _spawnParticles(it.x + 14, it.y + 14, const Color(0xFFF97316), 14, 3.5, isStar: true);
        _spawnShockwave(it.x + 14, it.y + 14, 54, const Color(0xFFF97316));
        _spawnFloatingText(it.x + 14, it.y, 'FIRE LV.${_player.weaponLevel}!', const Color(0xFFFB923C));
      } else if (it.type == 'perisai') {
        _player.shieldCharges += 1;
        _player.shieldActiveTimer = 5.0;
        _audio.playSfx('shield');
        _spawnParticles(it.x + 14, it.y + 14, const Color(0xFF38BDF8), 14, 3.5, isStar: true);
        _spawnShockwave(it.x + 14, it.y + 14, 54, const Color(0xFF38BDF8));
        _spawnFloatingText(it.x + 14, it.y, 'SHIELD!', const Color(0xFF38BDF8));
      }
      _activeZone.items.removeAt(i);
    }

    // Jebakan
    for (final hz in _activeZone.hazards) {
      if (_overlapRects(_player.x, _player.y, _player.w, _player.h, hz.x + 4, hz.y + 4, hz.w - 8, hz.h - 4)) {
        _damagePlayer(1);
      }
    }

    // AI Musuh & Boss
    final rng = math.Random();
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

        final double dist = _player.x - e.x;
        if (dist.abs() < 880) {
          e.facing = dist > 0 ? 1 : -1;
          e.actionTimer -= dt;
          if (e.actionTimer <= 0) {
            e.actionTimer = e.isFinalBoss ? diff.bossFireInterval * 0.85 : diff.bossFireInterval;
            _audio.playSfx('boss_roar');
            final double bx = e.facing == 1 ? e.x + e.w : e.x - 22;
            final double spdProj = 7.0 * diff.bossSpeedMult;

            if (e.isFinalBoss) {
              _projectiles.add(GameProjectile(owner: 'boss', x: bx, y: 404, w: 24, h: 20, vx: e.facing * spdProj, vy: 0, life: 2.6));
              _projectiles.add(GameProjectile(owner: 'boss', x: bx, y: 432, w: 24, h: 20, vx: e.facing * spdProj * 0.9, vy: 0, life: 2.6));
            } else {
              final double by = rng.nextBool() ? 404 : e.y + e.h * 0.45;
              _projectiles.add(GameProjectile(
                owner: 'boss',
                x: bx,
                y: by,
                w: 24,
                h: 20,
                vx: e.facing * spdProj,
                vy: e.type == 'boss_naga' ? (rng.nextDouble() - 0.4) * 1.6 : 0,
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

      if (_overlapRects(_player.x, _player.y, _player.w, _player.h, e.x, e.y, e.w, e.h)) {
        final bool stomp = _player.vy > 1.5 && (_player.y + _player.h - _player.vy) <= e.y + 20;
        if (stomp) {
          _player.vy = -10.5;
          _player.jumpsLeft = 1;
          _damageEnemy(i, _player.isSuper ? 2 : 1);
        } else {
          _damagePlayer(1);
        }
      }
    }

    // Update Partikel
    for (int i = _particles.length - 1; i >= 0; i--) {
      final pt = _particles[i];
      pt.x += pt.vx;
      pt.y += pt.vy;
      pt.vy += 0.18;
      pt.life -= dt;
      if (pt.life <= 0) _particles.removeAt(i);
    }

    // Update Gelombang Kejut (Shockwave)
    for (int i = _shockwaves.length - 1; i >= 0; i--) {
      final sw = _shockwaves[i];
      sw.life -= dt;
      final double progress = 1.0 - (sw.life / sw.maxLife).clamp(0.0, 1.0);
      sw.radius = 8 + (sw.maxRadius - 8) * progress;
      if (sw.life <= 0) _shockwaves.removeAt(i);
    }

    // Update Teks Melayang
    for (int i = _floatingTexts.length - 1; i >= 0; i--) {
      final ft = _floatingTexts[i];
      ft.y += ft.vy * dt;
      ft.life -= dt;
      if (ft.life <= 0) _floatingTexts.removeAt(i);
    }

    // Kamera mengikuti karakter
    final double targetCam = _player.x - _lastViewW * 0.32;
    _cameraX += (targetCam - _cameraX) * 0.14;
    _cameraX = _cameraX.clamp(0.0, math.max(0.0, _activeZone.width - _lastViewW));
  }

  void _breakCrate(int idx) {
    final crate = _activeZone.solids[idx];
    _audio.playSfx('crate');
    _spawnParticles(crate.x + 22, crate.y + 22, const Color(0xFFD97706), 14, 4.0);
    _spawnShockwave(crate.x + 22, crate.y + 22, 46, const Color(0xFFFBBF24));
    _activeZone.items.add(GameItem(
      type: crate.drop ?? 'koin',
      x: crate.x + 7,
      y: crate.y + 6,
      w: 30,
      h: 30,
    ));
    _activeZone.solids.removeAt(idx);
  }

  void _damageEnemy(int idx, int dmg) {
    final e = _activeZone.enemies[idx];
    e.hp -= dmg;
    e.hitFlash = 0.15;
    _screenShake = 5;
    _spawnFloatingText(e.x + e.w / 2, e.y - 6, '-$dmg', const Color(0xFFFACC15));

    if (e.hp <= 0) {
      _audio.playSfx('enemy_kill');
      _spawnParticles(e.x + e.w / 2, e.y + e.h / 2, const Color(0xFFA3E635), 18, 4.5, isStar: true);
      _spawnShockwave(e.x + e.w / 2, e.y + e.h / 2, e.type.startsWith('boss_') ? 110 : 54, const Color(0xFFA3E635));
      final bool isBoss = e.type.startsWith('boss_');
      _activeZone.enemies.removeAt(idx);

      if (isBoss) {
        _player.pose = 'victory';
        _audio.playSfx('victory');
        if (_currentLevelNum < totalLevels) {
          final int nextLvl = _currentLevelNum + 1;
          if (nextLvl > _unlockedMaxLevel) {
            _unlockedMaxLevel = nextLvl;
          }
          _gameState = GameState.levelClear;
          Future.delayed(const Duration(milliseconds: 1400), () {
            if (!mounted) return;
            _loadLevel(nextLvl, keepGear: true);
            setState(() => _gameState = GameState.playing);
          });
        } else {
          _gameState = GameState.victory;
        }
      }
    } else {
      _audio.playSfx('hit');
    }
  }

  void _damagePlayer(int dmg, {bool ignoreShield = false}) {
    if (!ignoreShield && (_player.invulnTimer > 0 || _player.shieldActiveTimer > 0)) return;

    if (_player.isSuper && !ignoreShield) {
      _player.isSuper = false;
      _player.invulnTimer = 1.2;
      _screenShake = 7;
      _audio.playSfx('hit');
      _spawnShockwave(_player.x + _player.w / 2, _player.y + _player.h / 2, 55, const Color(0xFFEF4444));
      return;
    }

    _player.lives = math.max(0, _player.lives - dmg);
    _player.invulnTimer = 1.35;
    _player.vy = -7.5;
    _screenShake = 9;
    _audio.playSfx('hit');
    _spawnParticles(_player.x + _player.w / 2, _player.y + _player.h / 2, const Color(0xFFEF4444), 14, 3.8);
    _spawnShockwave(_player.x + _player.w / 2, _player.y + _player.h / 2, 55, const Color(0xFFEF4444));

    if (_player.lives <= 0) {
      _player.pose = 'mati';
      _gameState = GameState.gameOver;
      _audio.playSfx('gameover');
    }
  }

  // ==========================================================================
  // UI LAYER (CANVAS, HUD, KONTROL MOBILE & MENU)
  // ==========================================================================
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_gameState == GameState.playing) {
          _pauseGameSafely();
        }
      },
      child: KeyboardListener(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: (event) {
        if (isDown && (key == LogicalKeyboardKey.keyZ || key == LogicalKeyboardKey.keyJ)) _onAttackPressed();
        if (isDown && (key == LogicalKeyboardKey.keyX || key == LogicalKeyboardKey.keyK)) _onShootPressed();
        if (isDown && (key == LogicalKeyboardKey.keyC || key == LogicalKeyboardKey.keyL)) _onShieldPressed();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final double aspect = constraints.maxWidth / math.max(1, constraints.maxHeight);
            final double viewH = aspect < 1 ? 620.0 : worldViewH;
            _lastViewW = viewH * aspect;

            return Stack(
              fit: StackFit.expand,
              children: [
                // 1. Kanvas Permainan Utama
                CustomPaint(
                  painter: WorldPainter(
                    levelCfg: _levelCfg,
                    levelData: _levelData,
                    activeZone: _activeZone,
                    player: _player,
                    projectiles: _projectiles,
                    particles: _particles,
                    shockwaves: _shockwaves,
                    floatingTexts: _floatingTexts,
                    missionProgress: _missionProgress,
                    cameraX: _cameraX,
                    time: _globalTime,
                    screenShake: _screenShake,
                    viewH: viewH,
                    viewW: _lastViewW,
                  ),
                ),

                // 2. HUD Minimalis Atas
                if (_gameState != GameState.menu)
                  SafeArea(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: _buildTopHud(),
                      ),
                    ),
                  ),

                // 3. Kontrol Stik Virtual (Kiri: Touch Round Transparan, Kanan: Solid Melebar)
                if (_gameState == GameState.playing)
                  SafeArea(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(28, 0, 28, 10),
                        child: _buildTouchControls(),
                      ),
                    ),
                  ),

                // 4. Menu Utama Super Simpel
                if (_gameState == GameState.menu) _buildMainMenu(),

                // 5. Pop-Up Modal (Jeda / Victory / Game Over)
                if (_gameState == GameState.paused ||
                    _gameState == GameState.victory ||
                    _gameState == GameState.gameOver)
                  _buildModalOverlay(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopHud() {
    final GameEnemy? boss = _activeZone.enemies
        .where((e) => e.type.startsWith('boss_'))
        .cast<GameEnemy?>()
        .firstWhere((e) => e != null, orElse: () => null);
    final bool showBossBar = boss != null && (_player.x - boss.x).abs() < 980;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xCC0F172A),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF334155)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < _player.maxLives; i++)
                    Icon(
                      Icons.favorite_rounded,
                      size: 16,
                      color: i < _player.lives ? const Color(0xFFEF4444) : Colors.white24,
                    ),
                  if (_player.shieldCharges > 0 || _player.shieldActiveTimer > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0x3338BDF8),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF38BDF8)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.shield_rounded, size: 13, color: Color(0xFF38BDF8)),
                          const SizedBox(width: 2),
                          Text(
                            '${_player.shieldCharges}',
                            style: const TextStyle(color: Color(0xFF7DD3FC), fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: const Color(0x33F97316),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFB923C)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.local_fire_department_rounded, size: 13, color: Color(0xFFFB923C)),
                        Text(
                          'Lv.${_player.weaponLevel}',
                          style: const TextStyle(color: Color(0xFFFDBA74), fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (showBossBar) ...[
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xDD0F172A),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFEF4444), width: 1.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.whatshot_rounded, color: Color(0xFFFACC15), size: 15),
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 110,
                      height: 8,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (boss.hp / math.max(1, boss.maxHp)).clamp(0.0, 1.0),
                          backgroundColor: const Color(0xFF1E293B),
                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFEF4444)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xCC0F172A),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xCCFACC15)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: _levelCfg.mission.map((m) {
              final cur = math.min(_missionProgress[m.type] ?? 0, m.requiredCount);
              final done = cur >= m.requiredCount;
              IconData icon = Icons.monetization_on_rounded;
              Color iconColor = const Color(0xFFFACC15);
              if (m.type == 'permata') {
                icon = Icons.diamond_rounded;
                iconColor = const Color(0xFF38BDF8);
              } else if (m.type == 'bintang') {
                icon = Icons.star_rounded;
                iconColor = const Color(0xFFFACC15);
              } else if (m.type == 'kunci') {
                icon = Icons.vpn_key_rounded;
                iconColor = const Color(0xFFFDE047);
              }

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Row(
                  children: [
                    Icon(icon, size: 15, color: iconColor),
                    const SizedBox(width: 3),
                    Text(
                      '$cur/${m.requiredCount}',
                      style: TextStyle(
                        color: done ? const Color(0xFF4ADE80) : Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),

        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFFBBF24),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFEF08A)),
              ),
              child: Text(
                'LV $_currentLevelNum/$totalLevels',
                style: const TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.w900, fontSize: 12),
              ),
            ),
            const SizedBox(width: 6),
            _HudIconButton(
              icon: _audio.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              iconColor: _audio.muted ? const Color(0xFFF87171) : Colors.white,
              onTap: () async {
                await _audio.setMuted(!_audio.muted);
                setState(() {});
              },
            ),
            const SizedBox(width: 6),
            _HudIconButton(
              icon: Icons.home_rounded,
              iconColor: Colors.white,
              onTap: () {
                if (_gameState == GameState.playing) {
                  _audio.stopBgm();
                  setState(() => _gameState = GameState.paused);
                }
              },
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
        // Kontrol Touch Round Analog Kiri TRANSPARAN (hanya garis lingkaran tipis & kenop transparan)
        _TouchRoundPad(
          width: 176,
          height: 132,
          onDirectionChanged: (left, right, down) {
            _keyLeft = left;
            _keyRight = right;
            _keyDown = down;
          },
        ),

        // Cluster Aksi Kanan solid (tidak transparan), melebar & digeser ke kiri
        SizedBox(
          width: 210,
          height: 136,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                top: 12,
                child: _VirtualStickButton(
                  size: 56,
                  color: const Color(0xFF0284C7),
                  borderColor: const Color(0xFFBAE6FD),
                  icon: Icons.shield_rounded,
                  iconSize: 27,
                  onDown: () => _onShieldPressed(),
                  onUp: () {},
                ),
              ),
              Positioned(
                left: 16,
                bottom: 0,
                child: _VirtualStickButton(
                  size: 62,
                  color: const Color(0xFFEA580C),
                  borderColor: const Color(0xFFFED7AA),
                  icon: Icons.local_fire_department_rounded,
                  iconSize: 31,
                  onDown: () => _onShootPressed(),
                  onUp: () {},
                ),
              ),
              Positioned(
                right: 76,
                top: 0,
                child: _VirtualStickButton(
                  size: 62,
                  color: const Color(0xFF4F46E5),
                  borderColor: const Color(0xFFC7D2FE),
                  icon: Icons.bolt_rounded,
                  iconSize: 33,
                  onDown: () => _onAttackPressed(),
                  onUp: () {},
                ),
              ),
              Positioned(
                right: 4,
                bottom: 0,
                child: _VirtualStickButton(
                  size: 74,
                  color: const Color(0xFF059669),
                  borderColor: const Color(0xFFA7F3D0),
                  icon: Icons.keyboard_double_arrow_up_rounded,
                  iconSize: 40,
                  onDown: () => _onJumpPressed(),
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
    final cfg = _getLevelConfig(_selectedMenuLevel);

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF38BDF8), Color(0xFF7DD3FC), Color(0xFF34D399)],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                      Shadow(color: Color(0x880F172A), offset: Offset(0, 3), blurRadius: 2),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xCC0F172A),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFFDE047), width: 2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: () {
                          _audio.playSfx('coin');
                          setState(() {
                            _selectedMenuLevel = _selectedMenuLevel > 1 ? _selectedMenuLevel - 1 : _unlockedMaxLevel;
                          });
                        },
                        icon: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 28),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          children: [
                            Text(
                              'STAGE $_selectedMenuLevel / $totalLevels',
                              style: const TextStyle(color: Color(0xFFFDE047), fontWeight: FontWeight.w900, fontSize: 15),
                            ),
                            const SizedBox(height: 2),
                            Icon(cfg.theme.icon, color: Colors.white, size: 18),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          _audio.playSfx('coin');
                          setState(() {
                            _selectedMenuLevel = _selectedMenuLevel < _unlockedMaxLevel ? _selectedMenuLevel + 1 : 1;
                          });
                        },
                        icon: const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 28),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: Difficulty.values.map((diffKey) {
                    final dCfg = kDifficultyConfigs[diffKey]!;
                    return ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: dCfg.color,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(132, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(color: dCfg.borderColor, width: 2.5),
                        ),
                        elevation: 5,
                      ),
                      onPressed: () {
                        _difficulty = diffKey;
                        _loadLevel(_selectedMenuLevel, keepGear: false);
                        _resumeTickerSafely();
                        _audio.startBgm();
                        setState(() => _gameState = GameState.playing);
                      },
                      child: Text(
                        dCfg.label,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 1),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModalOverlay() {
    final bool isPaused = _gameState == GameState.paused;
    final bool isVictory = _gameState == GameState.victory;

    final String title = isPaused
        ? 'JEDA'
        : isVictory
            ? 'TAMAT 50 STAGE!'
            : 'COBA LAGI';
    final IconData topIcon = isPaused
        ? Icons.pause_circle_filled_rounded
        : isVictory
            ? Icons.emoji_events_rounded
            : Icons.refresh_rounded;
    final Color accentColor = isPaused
        ? const Color(0xFF1E293B)
        : isVictory
            ? const Color(0xFF059669)
            : const Color(0xFFE11D48);

    return Container(
      color: const Color(0xBB020617),
      child: Center(
        child: Container(
          width: 280,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFFFBBF24), width: 4),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(topIcon, size: 48, color: accentColor),
              const SizedBox(height: 6),
              Text(
                title,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: accentColor),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  if (isPaused)
                    _ModalActionButton(
                      color: const Color(0xFF10B981),
                      borderColor: const Color(0xFFA7F3D0),
                      icon: Icons.play_arrow_rounded,
                      onTap: () {
                        _resumeTickerSafely();
                        _audio.startBgm();
                        setState(() => _gameState = GameState.playing);
                      },
                    ),
                  _ModalActionButton(
                    color: const Color(0xFFF59E0B),
                    borderColor: const Color(0xFFFDE68A),
                    icon: Icons.replay_rounded,
                    onTap: () {
                      _loadLevel(_currentLevelNum, keepGear: false);
                      _resumeTickerSafely();
                      _audio.startBgm();
                      setState(() => _gameState = GameState.playing);
                    },
                  ),
                  _ModalActionButton(
                    color: const Color(0xFF0EA5E9),
                    borderColor: const Color(0xFFBAE6FD),
                    icon: Icons.home_rounded,
                    onTap: () {
                      _audio.stopAll();
                      _resumeTickerSafely();
                      _selectedMenuLevel = _currentLevelNum;
                      setState(() => _gameState = GameState.menu);
                    },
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
// KOMPONEN WIDGET TOMBOL VIRTUAL & TOUCH ROUND ANALOG KIRI TRANSPARAN
// ============================================================================
