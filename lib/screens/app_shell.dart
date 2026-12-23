import 'package:material_ui/material_ui.dart';

import '../state/ledger_controller.dart';
import '../theme/app_theme.dart';
import 'customers_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'reminders_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});

  final LedgerController controller;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final urgentCount = widget.controller.urgentReminderCount;

        return Scaffold(
          body: IndexedStack(
            index: _selectedIndex,
            children: [
              HomeScreen(
                controller: widget.controller,
                onJumpToReminders: () => setState(() => _selectedIndex = 2),
                onJumpToCustomers: () => setState(() => _selectedIndex = 1),
              ),
              CustomersScreen(controller: widget.controller),
              RemindersScreen(controller: widget.controller),
              HistoryScreen(controller: widget.controller),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard_rounded),
                label: 'Home',
              ),
              const NavigationDestination(
                icon: Icon(Icons.people_outline_rounded),
                selectedIcon: Icon(Icons.people_rounded),
                label: 'Customers',
              ),
              NavigationDestination(
                icon: _ReminderBadgeIcon(
                  icon: Icons.notifications_outlined,
                  count: urgentCount,
                ),
                selectedIcon: _ReminderBadgeIcon(
                  icon: Icons.notifications_rounded,
                  count: urgentCount,
                ),
                label: 'Reminders',
              ),
              const NavigationDestination(
                icon: Icon(Icons.history_rounded),
                selectedIcon: Icon(Icons.history_rounded),
                label: 'History',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ReminderBadgeIcon extends StatelessWidget {
  const _ReminderBadgeIcon({required this.icon, required this.count});

  final IconData icon;
  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return Icon(icon);
    return Badge(
      backgroundColor: AppColors.overdue,
      label: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
      ),
      child: Icon(icon),
    );
  }
}
