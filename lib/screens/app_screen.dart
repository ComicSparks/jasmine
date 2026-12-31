import 'package:flutter/material.dart';
import 'package:jasmine/configs/versions.dart';
import 'package:jasmine/screens/browser_screen.dart';
import 'package:jasmine/screens/comic_search_screen.dart';
import 'package:jasmine/screens/components/badge.dart';
import 'package:jasmine/screens/components/floating_search_bar.dart';
import 'package:jasmine/screens/components/floating_tab_bar.dart';
import 'package:jasmine/screens/shelf_screen.dart';
import 'package:jasmine/screens/user_screen.dart';

import 'components/app_nav.dart';
import 'components/comic_floating_search_bar.dart';

class AppScreen extends StatefulWidget {
  const AppScreen({Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => _AppScreenState();
}

class _AppScreenState extends State<AppScreen> {
  final _searchBarController = FloatingSearchBarController();

  late final List<AppScreenData> _screens = [
    AppScreenData(
      BrowserScreenWrapper(searchBarController: _searchBarController),
      '浏览',
      const Icon(Icons.menu_book_outlined),
      const Icon(Icons.menu_book),
    ),
    const AppScreenData(
      ShelfScreen(visible: false),
      '书架',
      const Icon(Icons.collections_bookmark_outlined),
      const Icon(Icons.collections_bookmark),
    ),
    const AppScreenData(
      UserScreen(),
      '我的',
      VersionBadged(child: Icon(Icons.image_outlined)),
      VersionBadged(child: Icon(Icons.image)),
    ),
  ];

  @override
  void initState() {
    super.initState();
    shelfTabEvent.subscribe(_onShelfTab);
    Future.delayed(Duration.zero, () async {
      versionPop(context);
      versionEvent.subscribe(_versionSub);
    });
  }

  @override
  void dispose() {
    shelfTabEvent.unsubscribe(_onShelfTab);
    versionEvent.unsubscribe(_versionSub);
    _pageController.dispose();
    super.dispose();
  }

  void _onShelfTab(ShelfTabEventArgs? args) {
    if (!mounted) return;
    _onItemTapped(1);
  }

  _versionSub(_) {
    versionPop(context);
  }

  var _selectedIndex = 0;
  late final _pageController = PageController(initialPage: 0);

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    _pageController.jumpToPage(
      index,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ComicFloatingSearchBarScreen(
      onQuery: (value) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) {
          return ComicSearchScreen(initKeywords: value);
        }));
      },
      controller: _searchBarController,
      child: floatingTabShell(
        context: context,
        body: PageView(
          physics: const NeverScrollableScrollPhysics(),
          allowImplicitScrolling: false,
          controller: _pageController,
          onPageChanged: (index) {
            setState(() {
              _selectedIndex = index;
            });
          },
          children: [
            _screens[0].screen,
            ShelfScreen(visible: _selectedIndex == 1),
            _screens[2].screen,
          ],
        ),
        index: _selectedIndex,
        onChanged: _onItemTapped,
        items: [
          for (final e in _screens)
            FloatingTabItem(
              label: e.title,
              icon: e.icon,
              activeIcon: e.activeIcon,
            ),
        ],
      ),
    );
  }
}

class AppScreenData {
  final Widget screen;
  final String title;
  final Widget icon;
  final Widget activeIcon;

  const AppScreenData(this.screen, this.title, this.icon, this.activeIcon);
}
