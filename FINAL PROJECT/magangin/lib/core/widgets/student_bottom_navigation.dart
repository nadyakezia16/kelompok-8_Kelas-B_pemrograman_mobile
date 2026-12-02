
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

class StudentBottomNavigation extends StatelessWidget {
  final int currentIndex;

  const StudentBottomNavigation({
    super.key,
    required this.currentIndex,
  });

  static const Color white = Color(0xFFFFFFFF);
  static const Color blue = Color(0xFF3478D4);
  static const Color secondary = Color(0xFF5B6B85);

  void _onTap(BuildContext context, int index) {
    if (index == currentIndex) return;

    switch (index) {
      case 0:
        context.go('/home');
        break;
      case 1:
        context.go('/saved');
        break;
      case 2:
        context.go('/applications');
        break;
      case 3:
        context.go('/profile');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    const items = [
      _NavItem(Icons.home_outlined, Icons.home, 'Home'),
      _NavItem(Icons.bookmark_border, Icons.bookmark, 'Tersimpan'),
      _NavItem(Icons.work_outline, Icons.work, 'Lamaran'),
      _NavItem(Icons.person_outline, Icons.person, 'Profil'),
    ];

      return Material(
        color: white,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(
                color: Color(0xFFE2E8F4),
                width: 0.5,
              ),
            ),
          ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 68),
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final selected = currentIndex == index;

              return Expanded(
                child: InkWell(
                  onTap: () => _onTap(context, index),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          selected ? item.activeIcon : item.icon,
                          size: 24,
                          color: selected ? blue : secondary,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 11,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: selected ? blue : secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    ),
  );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _NavItem(this.icon, this.activeIcon, this.label);
}
