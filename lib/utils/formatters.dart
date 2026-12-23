import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static final DateFormat _shortDate = DateFormat('d MMM');
  static final DateFormat _dateWithYear = DateFormat('d MMM yyyy');
  static final DateFormat _dateTime = DateFormat('d MMM, h:mm a');
  static final DateFormat _timeOnly = DateFormat('h:mm a');

  static String formatShortDate(DateTime dt) {
    final now = DateTime.now();
    if (dt.year == now.year) return _shortDate.format(dt);
    return _dateWithYear.format(dt);
  }

  static String formatDateTime(DateTime dt) => _dateTime.format(dt);

  static String formatTime(DateTime dt) => _timeOnly.format(dt);

  static String formatDayGroup(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dt.year, dt.month, dt.day);
    final diffDays = today.difference(target).inDays;
    if (diffDays == 0) return 'Today';
    if (diffDays == 1) return 'Yesterday';
    if (diffDays == -1) return 'Tomorrow';
    if (dt.year == now.year) return DateFormat('EEEE, d MMM').format(dt);
    return _dateWithYear.format(dt);
  }

  static String formatRelativeSync(DateTime? dt) {
    if (dt == null) return 'Not synced yet';
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 10) return 'Just now';
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return _timeOnly.format(dt);
  }

  static String formatDeadlineStatus(DateTime deadline) {
    final now = DateTime.now();
    final diff = deadline.difference(now);
    if (diff.isNegative) {
      final overdue = diff.abs();
      if (overdue.inDays >= 1) {
        return 'Overdue ${overdue.inDays}d';
      }
      if (overdue.inHours >= 1) {
        return 'Overdue ${overdue.inHours}h';
      }
      final mins = overdue.inMinutes.clamp(1, 59);
      return 'Overdue ${mins}m';
    }
    if (diff.inHours < 1) {
      final mins = diff.inMinutes.clamp(1, 59);
      return 'Due in ${mins}m';
    }
    if (diff.inHours < 24) {
      return 'Due in ${diff.inHours}h';
    }
    return 'Due ${formatShortDate(deadline)}';
  }
}
