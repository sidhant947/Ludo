import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../models/ludo_models.dart';
import '../services/audio_service.dart';
import '../services/haptic_service.dart';
import '../services/storage_service.dart';

enum LudoEffectType { capture, homeGoal, safeLanding, threeSixes }

class LudoBoardEffect {
  const LudoBoardEffect({
    required this.id,
    required this.type,
    required this.player,
    this.coord,
  });

  final int id;
  final LudoEffectType type;
  final LudoPlayer player;
  final (double, double)? coord;
}

class LudoGameController extends ChangeNotifier {
  LudoGameController({
    int? humanCount,
    int? botCount,
    int? playerCount,
    bool? vsBot,
    List<LudoPlayer>? activePlayers,
    Map<LudoPlayer, LudoPlayerType>? playerTypes,
    Map<LudoPlayer, String>? playerNames,
  }) {
    final humans = humanCount ?? (vsBot == true ? 1 : (playerCount ?? 4));
    final bots = botCount ?? (vsBot == true ? (playerCount ?? 4) - 1 : 0);
    _initGame(
      humans,
      bots,
      customActivePlayers: activePlayers,
      customPlayerTypes: playerTypes,
      customPlayerNames: playerNames,
    );
    StorageService.saveGameState(toJson());
  }

  late int humanCount;
  late int botCount;
  final Random _random = Random();
  late List<LudoPlayer> activePlayers;
  late Map<LudoPlayer, LudoPlayerType> playerTypes;
  late Map<LudoPlayer, String> playerNames;
  late List<LudoToken> allTokens;
  late Map<LudoPlayer, int> playerDice;

  int _currentPlayerIndex = 0;
  int? _currentDice;
  bool _isRolling = false;
  bool _isMoving = false;
  LudoToken? _movingToken;
  bool _canRoll = true;
  List<LudoToken> _movableTokens = [];
  int _consecutiveSixes = 0;
  LudoPlayer? _winner;
  bool _isGameOver = false;
  List<LudoPlayer> _finishedRankings = [];
  bool _isDisposed = false;
  int _effectId = 0;
  LudoBoardEffect? _lastEffect;

  LudoPlayer get currentPlayer => activePlayers[_currentPlayerIndex];
  LudoPlayerType get currentPlayerType => playerTypes[currentPlayer]!;
  int? get currentDice => _currentDice;
  bool get isRolling => _isRolling;
  bool get isMoving => _isMoving;
  LudoToken? get movingToken => _movingToken;
  bool get canRoll => _canRoll;
  int get consecutiveSixes => _consecutiveSixes;
  List<LudoToken> get movableTokens => _movableTokens;
  LudoPlayer? get winner => _winner;
  bool get isGameOver => _isGameOver;
  List<LudoPlayer> get rankings => List.unmodifiable(_finishedRankings);
  LudoBoardEffect? get lastEffect => _lastEffect;
  bool hasPlayerFinished(LudoPlayer player) => _finishedRankings.contains(player);
  bool get allHumansFinished {
    final humans = activePlayers.where((p) => playerTypes[p] == LudoPlayerType.human);
    return humans.isNotEmpty && humans.every(hasPlayerFinished);
  }

  void _emitEffect(LudoEffectType type, LudoPlayer player, [(double, double)? coord]) {
    _lastEffect = LudoBoardEffect(
      id: ++_effectId,
      type: type,
      player: player,
      coord: coord,
    );
  }

  int getDiceFor(LudoPlayer player) => playerDice[player] ?? 1;

  String getPlayerName(LudoPlayer player) {
    final custom = playerNames[player];
    if (custom != null && custom.trim().isNotEmpty) {
      return custom.trim();
    }
    return player.name;
  }

  void _initGame(
    int humans,
    int bots, {
    List<LudoPlayer>? customActivePlayers,
    Map<LudoPlayer, LudoPlayerType>? customPlayerTypes,
    Map<LudoPlayer, String>? customPlayerNames,
  }) {
    humanCount = humans;
    botCount = bots;
    if (customActivePlayers != null && customActivePlayers.isNotEmpty) {
      activePlayers = List.from(customActivePlayers);
    } else {
      final count = (humans + bots).clamp(2, 4);
      if (count == 2) {
        activePlayers = [LudoPlayer.red, LudoPlayer.yellow];
      } else if (count == 3) {
        activePlayers = [LudoPlayer.red, LudoPlayer.green, LudoPlayer.yellow];
      } else {
        activePlayers = [LudoPlayer.red, LudoPlayer.green, LudoPlayer.yellow, LudoPlayer.blue];
      }
    }

    if (customPlayerTypes != null) {
      playerTypes = Map.from(customPlayerTypes);
    } else {
      playerTypes = {};
      for (int i = 0; i < activePlayers.length; i++) {
        final p = activePlayers[i];
        playerTypes[p] = i < humans ? LudoPlayerType.human : LudoPlayerType.bot;
      }
    }

    playerNames = customPlayerNames != null ? Map.from(customPlayerNames) : {};

    allTokens = [];
    for (final p in activePlayers) {
      for (int id = 0; id < 4; id++) {
        allTokens.add(LudoToken(id: id, player: p));
      }
    }

    playerDice = {for (final p in activePlayers) p: 1};

    _currentPlayerIndex = 0;
    _currentDice = null;
    _isRolling = false;
    _isMoving = false;
    _movingToken = null;
    _canRoll = true;
    _movableTokens = [];
    _consecutiveSixes = 0;
    _winner = null;
    _isGameOver = false;
    _finishedRankings = [];

    _checkBotTurn();
  }

  void resetGame({
    int? humanCount,
    int? botCount,
    int? playerCount,
    bool? vsBot,
    List<LudoPlayer>? activePlayers,
    Map<LudoPlayer, LudoPlayerType>? playerTypes,
    Map<LudoPlayer, String>? playerNames,
  }) {
    final humans = humanCount ?? (vsBot != null ? (vsBot ? 1 : (playerCount ?? this.humanCount)) : this.humanCount);
    final bots = botCount ?? (vsBot != null ? (vsBot ? (playerCount ?? (this.humanCount + this.botCount)) - 1 : 0) : this.botCount);
    _initGame(
      humans,
      bots,
      customActivePlayers: activePlayers ?? this.activePlayers,
      customPlayerTypes: playerTypes ?? this.playerTypes,
      customPlayerNames: playerNames ?? this.playerNames,
    );
    notifyListeners();
  }

  List<LudoToken> getTokensFor(LudoPlayer player) {
    return allTokens.where((t) => t.player == player).toList();
  }

  Future<void> rollDice() async {
    if (!_canRoll || _isRolling || _isMoving || _isGameOver) return;
    if (_finishedRankings.contains(currentPlayer)) return;

    _isRolling = true;
    _movableTokens = [];
    notifyListeners();
    HapticService.selection();
    AudioService.playDice();

    for (int i = 0; i < 6; i++) {
      if (_isDisposed || _isGameOver) return;
      _currentDice = _random.nextInt(6) + 1;
      playerDice[currentPlayer] = _currentDice!;
      notifyListeners();
      HapticService.selection();
      await Future.delayed(const Duration(milliseconds: 65));
    }
    if (_isDisposed || _isGameOver) return;

    _currentDice = _random.nextInt(6) + 1;
    playerDice[currentPlayer] = _currentDice!;
    _isRolling = false;
    _canRoll = false;
    if (_currentDice == 6) {
      HapticService.heavy();
    } else {
      HapticService.medium();
    }

    if (_currentDice == 6) {
      _consecutiveSixes++;
      if (_consecutiveSixes >= 3) {
        _consecutiveSixes = 0;
        _emitEffect(LudoEffectType.threeSixes, currentPlayer);
        _passTurn();
        return;
      }
    } else {
      _consecutiveSixes = 0;
    }

    _movableTokens = _computeMovableTokens(currentPlayer, _currentDice!);
    notifyListeners();

    if (_movableTokens.isEmpty) {
      await Future.delayed(const Duration(milliseconds: 700));
      if (!_isDisposed && !_isGameOver) {
        _passTurn();
      }
    } else if (currentPlayerType == LudoPlayerType.bot) {
      await Future.delayed(const Duration(milliseconds: 550));
      if (!_isDisposed && !_isGameOver) {
        _handleBotMove();
      }
    } else if (_movableTokens.length == 1) {
      await Future.delayed(const Duration(milliseconds: 380));
      if (!_isDisposed && !_isGameOver && _movableTokens.length == 1) {
        moveToken(_movableTokens.first);
      }
    }
  }

  List<LudoToken> _computeMovableTokens(LudoPlayer player, int dice) {
    final tokens = getTokensFor(player);
    final valid = <LudoToken>[];

    for (final token in tokens) {
      if (token.isAtYard) {
        if (dice == 6) {
          valid.add(token);
        }
      } else if (!token.isHome) {
        if (token.step + dice <= 56) {
          valid.add(token);
        }
      }
    }

    return valid;
  }

  Future<void> moveToken(LudoToken token) async {
    if (_movableTokens.isEmpty || !_movableTokens.contains(token) || _isRolling || _isMoving || _isGameOver) {
      return;
    }

    _isMoving = true;
    _movingToken = token;
    _movableTokens = [];
    final dice = _currentDice!;
    bool bonusTurn = false;

    if (token.isAtYard) {
      token.step = 0;
      bonusTurn = true;
      HapticService.medium();
      notifyListeners();
      await Future.delayed(const Duration(milliseconds: 240));
    } else {
      for (int s = 0; s < dice; s++) {
        if (_isDisposed || _isGameOver) {
          _isMoving = false;
          _movingToken = null;
          return;
        }
        token.step++;
        HapticService.selection();
        notifyListeners();
        await Future.delayed(const Duration(milliseconds: 175));
      }

      if (token.step == 56) {
        _emitEffect(LudoEffectType.homeGoal, token.player, token.getPosition());
        HapticService.medium();
        notifyListeners();
        await Future.delayed(const Duration(milliseconds: 130));
        if (_isDisposed || _isGameOver) {
          _isMoving = false;
          _movingToken = null;
          return;
        }
        if (_hasPlayerWon(token.player)) {
          HapticService.vibrate();
          _recordPlayerFinished(token.player);
          _isMoving = false;
          _movingToken = null;
          if (_isGameOver) {
            notifyListeners();
            return;
          }
          _passTurn();
          return;
        }
        bonusTurn = true;
      } else if (token.step <= 50) {
        final trackIdx = token.trackIndex;
        if (!LudoTrack.isSafe(trackIdx)) {
          final opponents = allTokens.where(
            (t) => t.player != token.player && t.step >= 0 && t.step <= 50 && t.trackIndex == trackIdx,
          ).toList();

          if (opponents.isNotEmpty) {
            _emitEffect(LudoEffectType.capture, token.player, token.getPosition());
            bonusTurn = true;
            HapticService.heavy();
            notifyListeners();
            await Future.delayed(const Duration(milliseconds: 120));
            if (_isDisposed || _isGameOver) {
              _isMoving = false;
              _movingToken = null;
              return;
            }
            for (final opp in opponents) {
              opp.step = -1;
            }
            notifyListeners();
            await Future.delayed(const Duration(milliseconds: 180));
          }
        } else {
          _emitEffect(LudoEffectType.safeLanding, token.player, token.getPosition());
        }
      }
      if (dice == 6) {
        bonusTurn = true;
      }
    }

    _isMoving = false;
    _movingToken = null;
    notifyListeners();

    if (bonusTurn) {
      _canRoll = true;
      _currentDice = null;
      notifyListeners();
      _checkBotTurn();
    } else {
      _passTurn();
    }
  }

  void _completeGame() {
    _isGameOver = true;
    _winner = _finishedRankings.first;
    _canRoll = false;
    _isRolling = false;
    _isMoving = false;
    _movingToken = null;
    _movableTokens = [];
    StorageService.recordGameResult(
      won: _winner != null && playerTypes[_winner] == LudoPlayerType.human,
    );
  }

  void _recordPlayerFinished(LudoPlayer player) {
    if (_finishedRankings.contains(player)) return;
    _finishedRankings.add(player);
    if (_finishedRankings.length >= activePlayers.length - 1) {
      final remaining = activePlayers.firstWhere(
        (p) => !_finishedRankings.contains(p),
      );
      _finishedRankings.add(remaining);
      _completeGame();
    }
  }

  void _passTurn() {
    _currentDice = null;
    _movableTokens = [];
    _canRoll = true;
    if (_isGameOver) return;
    int attempts = 0;
    do {
      _currentPlayerIndex = (_currentPlayerIndex + 1) % activePlayers.length;
      attempts++;
    } while (_finishedRankings.contains(currentPlayer) && attempts < activePlayers.length);
    notifyListeners();
    _checkBotTurn();
  }

  void _checkBotTurn() {
    if (_isGameOver || _isDisposed) return;
    if (_finishedRankings.contains(currentPlayer)) return;
    if (currentPlayerType == LudoPlayerType.bot && _canRoll) {
      Future.delayed(const Duration(milliseconds: 700), () {
        if (!_isDisposed && !_isGameOver && !_finishedRankings.contains(currentPlayer) && currentPlayerType == LudoPlayerType.bot && _canRoll) {
          rollDice();
        }
      });
    }
  }

  void _handleBotMove() {
    if (_movableTokens.isEmpty || _isDisposed) return;

    LudoToken? bestToken;

    for (final t in _movableTokens) {
      if (t.step >= 0 && t.step + _currentDice! <= 50) {
        final targetIdx = (t.player.startIndex + t.step + _currentDice!) % 52;
        if (!LudoTrack.isSafe(targetIdx)) {
          final hitsOpponent = allTokens.any(
            (o) => o.player != t.player && o.step >= 0 && o.step <= 50 && o.trackIndex == targetIdx,
          );
          if (hitsOpponent) {
            bestToken = t;
            break;
          }
        }
      }
    }

    bestToken ??= _movableTokens.firstWhere(
      (t) => t.step + _currentDice! == 56,
      orElse: () => _movableTokens.firstWhere(
        (t) => t.isAtYard,
        orElse: () => _movableTokens.reduce(
          (a, b) => a.step > b.step ? a : b,
        ),
      ),
    );

    moveToken(bestToken);
  }

  bool _hasPlayerWon(LudoPlayer player) {
    return allTokens.where((t) => t.player == player).every((t) => t.isHome);
  }

  void endGame() {
    if (_isGameOver || activePlayers.isEmpty) return;
    final remaining = activePlayers.where((p) => !_finishedRankings.contains(p)).toList()
      ..sort((a, b) {
        int score(LudoPlayer p) => getTokensFor(p).fold(0, (sum, t) => sum + t.step);
        return score(b).compareTo(score(a));
      });
    _finishedRankings.addAll(remaining);
    _completeGame();
    notifyListeners();
  }

  void triggerVictory([dynamic rankingOrWinner]) {
    if (_isGameOver || activePlayers.isEmpty) return;
    final List<LudoPlayer> order;
    if (rankingOrWinner is List<LudoPlayer> && rankingOrWinner.length == activePlayers.length) {
      order = List.from(rankingOrWinner);
    } else if (rankingOrWinner is LudoPlayer && activePlayers.contains(rankingOrWinner)) {
      final remaining = activePlayers.where((p) => p != rankingOrWinner).toList()..shuffle(_random);
      order = [rankingOrWinner, ...remaining];
    } else {
      final finished = List<LudoPlayer>.from(_finishedRankings);
      final remaining = activePlayers.where((p) => !finished.contains(p)).toList()..shuffle(_random);
      order = [...finished, ...remaining];
    }
    for (int i = 0; i < order.length - 1; i++) {
      final p = order[i];
      for (final token in allTokens.where((t) => t.player == p)) {
        token.step = 56;
      }
    }
    _finishedRankings = order;
    _completeGame();
    notifyListeners();
  }

  @override
  void notifyListeners() {
    super.notifyListeners();
    if (!_isDisposed && !_isRolling && !_isMoving) {
      if (_isGameOver) {
        StorageService.clearGameState();
      } else {
        StorageService.saveGameState(toJson());
      }
    }
  }

  Map<String, dynamic> toJson() => {
    'humanCount': humanCount,
    'botCount': botCount,
    'activePlayers': activePlayers.map((p) => p.name).toList(),
    'playerTypes': playerTypes.map((k, v) => MapEntry(k.name, v.name)),
    'playerNames': playerNames.map((k, v) => MapEntry(k.name, v)),
    'tokens': allTokens.map((t) => {'id': t.id, 'player': t.player.name, 'step': t.step}).toList(),
    'playerDice': playerDice.map((k, v) => MapEntry(k.name, v)),
    'currentPlayerIndex': _currentPlayerIndex,
    'currentDice': _currentDice,
    'canRoll': _canRoll,
    'consecutiveSixes': _consecutiveSixes,
    'finishedRankings': _finishedRankings.map((p) => p.name).toList(),
    'isGameOver': _isGameOver,
    'winner': _winner?.name,
  };

  factory LudoGameController.fromJson(Map<String, dynamic> json) {
    final active = (json['activePlayers'] as List)
        .map((n) => LudoPlayer.values.firstWhere((p) => p.name == n))
        .toList();
    final types = (json['playerTypes'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(
        LudoPlayer.values.firstWhere((p) => p.name == k),
        LudoPlayerType.values.firstWhere((t) => t.name == v),
      ),
    );
    final names = (json['playerNames'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(
        LudoPlayer.values.firstWhere((p) => p.name == k),
        v as String,
      ),
    );
    final controller = LudoGameController(
      humanCount: json['humanCount'] as int,
      botCount: json['botCount'] as int,
      activePlayers: active,
      playerTypes: types,
      playerNames: names,
    );
    controller.allTokens = (json['tokens'] as List).map((t) {
      final m = t as Map<String, dynamic>;
      return LudoToken(
        id: m['id'] as int,
        player: LudoPlayer.values.firstWhere((p) => p.name == m['player']),
        step: m['step'] as int,
      );
    }).toList();
    controller.playerDice = (json['playerDice'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(
        LudoPlayer.values.firstWhere((p) => p.name == k),
        v as int,
      ),
    );
    controller._currentPlayerIndex = (json['currentPlayerIndex'] as int).clamp(0, active.length - 1);
    controller._currentDice = json['currentDice'] as int?;
    controller._canRoll = json['canRoll'] as bool;
    controller._consecutiveSixes = json['consecutiveSixes'] as int;
    controller._finishedRankings = (json['finishedRankings'] as List)
        .map((n) => LudoPlayer.values.firstWhere((p) => p.name == n))
        .toList();
    controller._isGameOver = json['isGameOver'] as bool;
    final winnerName = json['winner'] as String?;
    controller._winner = winnerName == null
        ? null
        : LudoPlayer.values.firstWhere((p) => p.name == winnerName);
    if (!controller._canRoll && controller._currentDice != null && !controller._isGameOver) {
      controller._movableTokens = controller._computeMovableTokens(
        controller.currentPlayer,
        controller._currentDice!,
      );
    }
    return controller;
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
