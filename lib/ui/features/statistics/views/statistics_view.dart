import 'package:material_ui/material_ui.dart';
import '../../../../services/storage_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/tangible_widgets.dart';

class StatisticsView extends StatefulWidget {
  const StatisticsView({super.key});

  @override
  State<StatisticsView> createState() => _StatisticsViewState();
}

class _StatisticsViewState extends State<StatisticsView> {
  int _gamesPlayed = 0;
  int _gamesWon = 0;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final stats = await StorageService.getStats();
    if (mounted) {
      setState(() {
        _gamesPlayed = stats.played;
        _gamesWon = stats.won;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final winRate = _gamesPlayed == 0 ? 0.0 : (_gamesWon / _gamesPlayed) * 100;

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 70,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(
            child: TangibleIconButton(
              icon: Icons.arrow_back_rounded,
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),
        title: Text(
          'Statistics',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 24,
            color: colors.text,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _StatCard(
                icon: Icons.sports_esports_rounded,
                iconBg: colors.sky.withValues(alpha: 0.3),
                iconColor: colors.skyText,
                label: 'Games Played',
                value: '$_gamesPlayed',
              ),
              const SizedBox(height: 14),
              _StatCard(
                icon: Icons.emoji_events_rounded,
                iconBg: colors.butter.withValues(alpha: 0.4),
                iconColor: colors.butterText,
                label: 'Games Won',
                value: '$_gamesWon',
              ),
              const SizedBox(height: 14),
              _StatCard(
                icon: Icons.percent_rounded,
                iconBg: colors.mint.withValues(alpha: 0.3),
                iconColor: colors.mintText,
                label: 'Win Percentage',
                value: '${winRate.toStringAsFixed(1)}%',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return TangibleCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              color: iconColor,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: colors.text,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              color: colors.text,
            ),
          ),
        ],
      ),
    );
  }
}
