import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../navigation.dart';
import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';
import '../providers/sale_provider.dart';

class AppDrawer extends StatelessWidget {
  final String currentRoute;

  const AppDrawer({super.key, required this.currentRoute});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final loc = context.watch<LocaleProvider>();
    final agent = authProvider.agent;

    final items = <_DrawerItem>[
      _DrawerItem('/home', loc.t('drawer_dashboard'), Icons.dashboard),
      _DrawerItem('/tasks', loc.t('drawer_tasks'), Icons.checklist),
      _DrawerItem('/create-sale', loc.t('drawer_new_sale'), Icons.add_shopping_cart),
      _DrawerItem('/sales', loc.t('drawer_sales_history'), Icons.history),
      _DrawerItem('/payments', loc.t('drawer_payments'), Icons.account_balance_wallet),
      _DrawerItem('/customers', loc.t('drawer_customers'), Icons.people),
      _DrawerItem('/products', loc.t('drawer_products'), Icons.inventory_2),
      _DrawerItem('/commissions', loc.t('drawer_commissions'), Icons.payments),
      _DrawerItem('/reports', loc.t('drawer_reports'), Icons.bar_chart),
      _DrawerItem('/golden-club', loc.t('drawer_golden_club'), Icons.workspace_premium),
      _DrawerItem('/profile', loc.t('drawer_profile'), Icons.person),
    ];

    return Drawer(
      // top: false - the blue header below runs under the status bar itself.
      // With a SafeArea on top, the strip behind the (white) clock/battery
      // icons was the drawer's near-white surface, so they vanished.
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(20, 20 + MediaQuery.paddingOf(context).top, 20, 20),
              color: Colors.blue.shade700,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: Colors.white,
                    child: Text(
                      (agent?.name.isNotEmpty ?? false) ? agent!.name[0].toUpperCase() : '?',
                      style: TextStyle(color: Colors.blue.shade700, fontWeight: FontWeight.bold, fontSize: 20),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          agent?.name ?? loc.t('drawer_default_agent'),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          agent?.email ?? '',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: items.map((item) {
                  final selected = item.route == currentRoute;
                  return ListTile(
                    leading: Icon(item.icon, color: selected ? Colors.blue.shade700 : Colors.grey.shade700),
                    title: Text(
                      item.label,
                      style: TextStyle(
                        color: selected ? Colors.blue.shade700 : Colors.black87,
                        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    selected: selected,
                    selectedTileColor: Colors.blue.shade50,
                    onTap: () {
                      // Grab everything needed BEFORE closing the drawer -
                      // popping it disposes this context.
                      final nav = Navigator.of(context);
                      final saleProvider = context.read<SaleProvider>();
                      nav.pop();
                      if (selected) return;

                      if (item.route == '/home') {
                        // Back to the dashboard (the root) - don't stack
                        // another copy on top.
                        nav.popUntil((route) => route.isFirst);
                        return;
                      }
                      if (item.route == '/create-sale') {
                        // An action rather than a section: keep the current
                        // screen underneath so Back returns to it.
                        saleProvider.startNewSale();
                        nav.pushNamed(item.route);
                        return;
                      }
                      // Switching between sections replaces the current one
                      // instead of piling screens up (every menu tap used to
                      // push a new page, so Back had to unwind them all).
                      if (currentRoute == '/home') {
                        nav.pushNamed(item.route);
                      } else {
                        nav.pushReplacementNamed(item.route);
                      }
                    },
                  );
                }).toList(),
              ),
            ),
            const Divider(height: 1),
            SwitchListTile(
              secondary: const Icon(Icons.language),
              title: Text(loc.t('drawer_language')),
              value: loc.isEnglish,
              onChanged: (value) => loc.setEnglish(value),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: Text(loc.t('drawer_logout'), style: const TextStyle(color: Colors.red)),
              onTap: () async {
                // Closing the drawer disposes this context almost immediately,
                // so the post-logout navigation must go through the app-level
                // navigatorKey rather than a context.mounted check here.
                Navigator.pop(context);
                await authProvider.logout();
                navigatorKey.currentState?.pushNamedAndRemoveUntil('/login', (route) => false);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem {
  final String route;
  final String label;
  final IconData icon;

  _DrawerItem(this.route, this.label, this.icon);
}
