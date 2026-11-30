import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../data/models.dart';
import 'widgets.dart';

class ChartPoint {
  const ChartPoint({
    required this.label,
    required this.incomeCents,
    required this.expenseCents,
  });

  final String label;
  final int incomeCents;
  final int expenseCents;

  static List<ChartPoint> daily(
    List<DailyTotal> totals,
    DateTime from,
    DateTime to,
  ) {
    final byDate = {for (final total in totals) AppDates.iso(total.date): total};
    final points = <ChartPoint>[];
    var cursor = AppDates.day(from);
    final end = AppDates.day(to);
    while (!cursor.isAfter(end)) {
      final total = byDate[AppDates.iso(cursor)];
      points.add(
        ChartPoint(
          label: cursor.day.toString().padLeft(2, '0'),
          incomeCents: total?.incomeCents ?? 0,
          expenseCents: total?.expenseCents ?? 0,
        ),
      );
      cursor = AppDates.addDays(cursor, 1);
    }
    return points;
  }

  static List<ChartPoint> bucketed(
    List<DailyTotal> totals,
    DateTime from,
    DateTime to,
  ) {
    final byDate = {for (final total in totals) AppDates.iso(total.date): total};
    final days = AppDates.daysBetween(from, to) + 1;
    final bucketSize = days <= 0 ? 1 : ((days + 44) / 45).ceil();
    final bucketCount = (days / bucketSize).ceil();
    final points = <ChartPoint>[];

    for (var index = 0; index < bucketCount; index++) {
      var income = 0;
      var expense = 0;
      for (var offset = 0; offset < bucketSize; offset++) {
        final date = AppDates.addDays(from, index * bucketSize + offset);
        if (date.isAfter(to)) break;
        final total = byDate[AppDates.iso(date)];
        income += total?.incomeCents ?? 0;
        expense += total?.expenseCents ?? 0;
      }
      final labelDate = AppDates.addDays(from, index * bucketSize);
      points.add(
        ChartPoint(
          label: bucketSize == 1
              ? AppDates.short(labelDate)
              : AppDates.bucket(labelDate),
          incomeCents: income,
          expenseCents: expense,
        ),
      );
    }
    return points;
  }
}

class MovementBarChart extends StatelessWidget {
  const MovementBarChart({super.key, required this.points, this.height = 190});

  final List<ChartPoint> points;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const EmptyState(
        title: 'No movements in this period',
        message: 'Income and expenses will appear here.',
        icon: Icons.bar_chart_outlined,
      );
    }

    final maxCents = points
        .map((point) => point.incomeCents > point.expenseCents
            ? point.incomeCents
            : point.expenseCents)
        .fold<int>(0, (a, b) => a > b ? a : b);
    final maxY = (maxCents / 100.0).ceilToDouble() < 10
        ? 10.0
        : ((maxCents / 100.0).ceil() / 10).ceil() * 10.0;
    final labelStep = (points.length / 8).ceil();

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          minY: 0,
          maxY: maxY,
          alignment: BarChartAlignment.spaceAround,
          barGroups: [
            for (var index = 0; index < points.length; index++)
              BarChartGroupData(
                x: index,
                barRods: [
                  BarChartRodData(
                    toY: points[index].incomeCents / 100.0,
                    color: AppColors.income,
                    width: 5,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                  ),
                  BarChartRodData(
                    toY: points[index].expenseCents / 100.0,
                    color: AppColors.expense,
                    width: 5,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                  ),
                ],
              ),
          ],
          titlesData: FlTitlesData(
            show: true,
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 34,
                getTitlesWidget: (value, meta) {
                  if (value == 0) return const SizedBox.shrink();
                  return Text(
                    value.toStringAsFixed(0),
                    style: const TextStyle(fontSize: 9, color: AppColors.muted),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 30,
                interval: 1,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= points.length || index % labelStep != 0) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      points[index].label,
                      style: const TextStyle(fontSize: 9, color: AppColors.muted),
                    ),
                  );
                },
              ),
            ),
          ),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (value) => const FlLine(
              color: AppColors.calendarBorder,
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
        ),
      ),
    );
  }
}

class CategoryPieChart extends StatelessWidget {
  const CategoryPieChart({super.key, required this.totals, this.height = 180});

  final List<CategoryTotal> totals;
  final double height;

  static const palette = [
    AppColors.primary,
    AppColors.expense,
    AppColors.income,
    AppColors.balanceAccent,
    Color(0xFF8B5CF6),
    Color(0xFF14B8A6),
    Color(0xFFF472B6),
    Color(0xFF64748B),
  ];

  @override
  Widget build(BuildContext context) {
    if (totals.isEmpty) {
      return const EmptyState(
        title: 'No category data for this period',
        message: 'Expenses will be grouped here.',
        icon: Icons.pie_chart_outline,
      );
    }

    return Column(
      children: [
        SizedBox(
          height: height,
          child: PieChart(
            PieChartData(
              sections: [
                for (var index = 0; index < totals.length; index++)
                  PieChartSectionData(
                    value: totals[index].amountCents.toDouble(),
                    color: palette[index % palette.length],
                    radius: 58,
                    showTitle: false,
                  ),
              ],
              centerSpaceRadius: 42,
              sectionsSpace: 2,
              startDegreeOffset: -90,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            for (var index = 0; index < totals.length; index++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: palette[index % palette.length],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${totals[index].category} · ${Money.format(totals[index].amountCents)}',
                    style: const TextStyle(fontSize: 10, color: AppColors.muted),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
