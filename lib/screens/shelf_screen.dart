import 'package:flutter/material.dart';
import 'package:jasmine/basic/navigator.dart';

import 'components/app_nav.dart';
import 'components/shelf_tabs.dart';
import 'downloads_screen.dart';
import 'favorites_screen.dart';
import 'view_log_screen.dart';

class ShelfScreen extends StatefulWidget {
  final bool visible;

  const ShelfScreen({super.key, this.visible = true});

  @override
  State<ShelfScreen> createState() => _ShelfScreenState();
}

class _ShelfScreenState extends State<ShelfScreen> with RouteAware {
  int _tab = 0;
  bool _visible = false;
  final _loaded = <int>{0};
  final _favouriteKey = GlobalKey<FavoritesScreenState>();
  final _downloadKey = GlobalKey<DownloadsScreenState>();
  final _historyKey = GlobalKey<ViewLogScreenState>();

  @override
  void initState() {
    super.initState();
    _visible = widget.visible;
    final pending = takePendingShelfTab();
    if (pending != null && pending >= 0 && pending <= 2) {
      _tab = pending;
      _loaded.add(pending);
    }
    shelfTabEvent.subscribe(_onShelfTab);
  }

  @override
  void didUpdateWidget(covariant ShelfScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) {
      _reloadLoadedTabs();
    }
    _visible = widget.visible;
  }

  @override
  void dispose() {
    shelfTabEvent.unsubscribe(_onShelfTab);
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  void _onShelfTab(ShelfTabEventArgs? args) {
    if (!mounted || args == null) return;
    takePendingShelfTab();
    _onTabChanged(args.tab);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) {
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void didPopNext() {
    if (!_visible) return;
    // 跳页、筛选等对话框关闭时不要重载，否则瀑布流/分页器会回到第一页。
    if (routeObserver.lastPoppedRoute is! PageRoute) {
      return;
    }
    _reloadLoadedTabs();
  }

  void _reloadTab(int tab) {
    switch (tab) {
      case 0:
        _favouriteKey.currentState?.reload();
        break;
      case 1:
        _downloadKey.currentState?.reload();
        break;
      case 2:
        _historyKey.currentState?.reload();
        break;
    }
  }

  void _reloadLoadedTabs() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final tab in _loaded) {
        _reloadTab(tab);
      }
    });
  }

  void _onTabChanged(int i) {
    if (i < 0 || i > 2) return;
    final alreadyLoaded = _loaded.contains(i);
    setState(() {
      _tab = i;
      _loaded.add(i);
    });
    if (!alreadyLoaded) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _reloadTab(i);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          SizedBox(height: MediaQuery.paddingOf(context).top),
          SizedBox(
            height: 50,
            child: Align(
              alignment: Alignment.centerLeft,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(top: 4, bottom: 10),
                child: ShelfTextTabs(
                  labels: const ["在线收藏", "离线下载", "浏览记录"],
                  index: _tab,
                  onChanged: _onTabChanged,
                ),
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                FavoritesScreen(key: _favouriteKey, embedded: true),
                _loaded.contains(1)
                    ? DownloadsScreen(key: _downloadKey, embedded: true)
                    : const SizedBox.shrink(),
                _loaded.contains(2)
                    ? ViewLogScreen(key: _historyKey, embedded: true)
                    : const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
