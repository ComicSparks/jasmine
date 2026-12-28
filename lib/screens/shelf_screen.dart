import 'package:flutter/material.dart';
import 'package:jasmine/basic/navigator.dart';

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
    routeObserver.unsubscribe(this);
    super.dispose();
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
    if (_visible) {
      _reloadLoadedTabs();
    }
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
