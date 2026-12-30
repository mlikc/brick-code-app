import 'package:material_ui/material_ui.dart';
import 'screens/blueprints_screen.dart';
import 'screens/lookup_screen.dart';
import 'screens/photo_scan_screen.dart';
import 'screens/tools_screen.dart';
import 'services/brick_repository.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BrickCodeApp());
}

class BrickCodeApp extends StatefulWidget {
  const BrickCodeApp({super.key});

  @override
  State<BrickCodeApp> createState() => _BrickCodeAppState();
}

class _BrickCodeAppState extends State<BrickCodeApp> {
  final BrickRepository _repo = BrickRepository();

  @override
  void initState() {
    super.initState();
    _repo.init();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _repo,
      builder: (context, _) {
        return MaterialApp(
          title: '砖码通 - 高德斯乐高零件查询',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: _repo.darkMode ? ThemeMode.dark : ThemeMode.light,
          home: _repo.isLoaded ? _HomeShell(repo: _repo) : const _SplashScreen(),
        );
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.blueprintDark,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.extension_rounded, size: 58, color: Color(0xFFFFD86B)),
            SizedBox(height: 14),
            Text(
              '砖码通',
              style: TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
            SizedBox(height: 6),
            Text(
              '正在加载高德斯 & 乐高零件对照库...',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            SizedBox(height: 22),
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                color: Color(0xFFFFD86B),
                strokeWidth: 2.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeShell extends StatefulWidget {
  final BrickRepository repo;

  const _HomeShell({required this.repo});

  @override
  State<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<_HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      LookupScreen(repo: widget.repo),
      PhotoScanScreen(repo: widget.repo),
      BlueprintsScreen(repo: widget.repo),
      ColorsScreen(repo: widget.repo),
      FavoritesAndBomScreen(repo: widget.repo),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.search_rounded),
            selectedIcon: Icon(Icons.search_rounded),
            label: '查零件',
          ),
          NavigationDestination(
            icon: Icon(Icons.camera_alt_outlined),
            selectedIcon: Icon(Icons.camera_alt_rounded),
            label: '拍照识别',
          ),
          NavigationDestination(
            icon: Icon(Icons.architecture_outlined),
            selectedIcon: Icon(Icons.architecture_rounded),
            label: '图纸库',
          ),
          NavigationDestination(
            icon: Icon(Icons.palette_outlined),
            selectedIcon: Icon(Icons.palette_rounded),
            label: '色号表',
          ),
          NavigationDestination(
            icon: Icon(Icons.checklist_rtl_outlined),
            selectedIcon: Icon(Icons.checklist_rtl_rounded),
            label: '清单',
          ),
        ],
      ),
    );
  }
}
