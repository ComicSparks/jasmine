import 'package:flutter/material.dart';
import 'package:jasmine/basic/commons.dart';
import 'package:jasmine/basic/methods.dart';
import 'package:jasmine/screens/components/comic_pager.dart';
import 'package:jasmine/screens/components/content_builder.dart';
import 'package:jasmine/screens/components/floating_search_bar.dart';

import '../configs/categories_sort.dart';
import '../configs/login.dart';
import 'components/browser_bottom_sheet.dart';
import 'components/comic_floating_search_bar.dart';
import 'components/content_error.dart';
import 'components/content_loading.dart';
import 'week_screen.dart';

class BrowserScreenWrapper extends StatefulWidget {
  final FloatingSearchBarController searchBarController;

  const BrowserScreenWrapper({Key? key, required this.searchBarController})
      : super(key: key);

  @override
  State<StatefulWidget> createState() => _BrowserScreenWrapperState();
}

class _BrowserScreenWrapperState extends State<BrowserScreenWrapper> {
  @override
  void initState() {
    loginEvent.subscribe(_setState);
    super.initState();
  }

  @override
  void dispose() {
    loginEvent.unsubscribe(_setState);
    super.dispose();
  }

  void _setState(_) {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    switch (loginStatus) {
      case LoginStatus.loginSuccess:
        return BrowserScreen(searchBarController: widget.searchBarController);
      case LoginStatus.loginField:
        return ContentError(
          error: "请先登录",
          stackTrace: StackTrace.current,
          onRefresh: () async {},
        );
      case LoginStatus.logging:
        return const ContentLoading(
          label: "登录中",
        );
      case LoginStatus.notSet:
        return ContentError(
          error: "请先登录",
          stackTrace: StackTrace.current,
          onRefresh: () async {},
        );
    }
  }
}

class BrowserScreen extends StatefulWidget {
  final FloatingSearchBarController searchBarController;

  const BrowserScreen({Key? key, required this.searchBarController})
      : super(key: key);

  @override
  State<StatefulWidget> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends State<BrowserScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late Future<CategoriesResponse> _future;
  late Key _key;
  String _slug = "";
  SortBy _sortBy = sortByDefault;
  int _tab = 0;

  Future<WeekData>? _weekFuture;
  Key _weekKey = UniqueKey();
  String _weekTypeId = "";
  String _weekPeriodId = "";
  WeekData? _weekData;

  Future<CategoriesResponse> _categories() async {
    final rsp = await methods.categories();
    blockStore = rsp.blocks;
    sortCategories(rsp.categories);
    return rsp;
  }

  @override
  void initState() {
    _future = _categories();
    _key = UniqueKey();
    super.initState();
    categoriesSortEvent.subscribe(_resort);
  }

  @override
  void dispose() {
    categoriesSortEvent.unsubscribe(_resort);
    super.dispose();
  }

  _resort(_) {
    setState(() {
      _future = _categories();
      _key = UniqueKey();
    });
  }

  Future<void> _openSearch() async {
    searchHistories = await methods.lastSearchHistories(20);
    widget.searchBarController.display(modifyInput: "");
  }

  void _applyWeekDefaults(WeekData week) {
    if (_weekPeriodId.isEmpty && week.categories.isNotEmpty) {
      _weekPeriodId = week.categories.first.id;
    }
    if (_weekTypeId.isEmpty && week.types.isNotEmpty) {
      _weekTypeId = week.types.reversed.first.id;
    }
  }

  void _ensureWeek() {
    _weekFuture ??= methods.week(0).then((week) {
      _weekData = week;
      _applyWeekDefaults(week);
      if (mounted) setState(() {});
      return week;
    });
  }

  Future<void> _pickCategory(List<Categories> categories) async {
    final chosen = await chooseListDialog(
      context,
      title: "选择分类",
      values: categories.map((e) => e.name).toList(),
    );
    if (chosen == null) return;
    final hit = categories.where((e) => e.name == chosen);
    if (hit.isEmpty) return;
    setState(() {
      _slug = hit.first.slug;
    });
  }

  Future<void> _pickSort() async {
    final target = await chooseSortBy(context);
    if (target != null) {
      setState(() {
        _sortBy = target;
      });
    }
  }

  Future<void> _pickWeekType() async {
    final data = _weekData;
    if (data == null) return;
    final types = data.types.reversed.toList();
    final chosen = await chooseListDialog(
      context,
      title: "选择分类",
      values: types.map((e) => e.displayTitle).toList(),
    );
    if (chosen == null) return;
    final hit = types.where((e) => e.displayTitle == chosen);
    if (hit.isEmpty) return;
    setState(() {
      _weekTypeId = hit.first.id;
    });
  }

  Future<void> _pickWeekPeriod() async {
    final data = _weekData;
    if (data == null) return;
    final chosen = await chooseListDialog(
      context,
      title: "选择期数",
      values: data.categories.map((e) => e.time).toList(),
    );
    if (chosen == null) return;
    final hit = data.categories.where((e) => e.time == chosen);
    if (hit.isEmpty) return;
    setState(() {
      _weekPeriodId = hit.first.id;
    });
  }

  String _categoryName(List<Categories> categories) {
    for (final c in categories) {
      if (c.slug == _slug) return c.name;
    }
    return categories.isEmpty ? "" : categories.first.name;
  }

  String _weekTypeName() {
    final data = _weekData;
    if (data == null) return "";
    for (final t in data.types) {
      if (t.id == _weekTypeId) return t.displayTitle;
    }
    return "";
  }

  String _weekPeriodName() {
    final data = _weekData;
    if (data == null) return "";
    for (final c in data.categories) {
      if (c.id == _weekPeriodId) return c.time;
    }
    return "";
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      body: ContentBuilder(
        key: _key,
        future: _future,
        onRefresh: () async {
          setState(() {
            _future = _categories();
            _key = UniqueKey();
          });
        },
        successBuilder: (
          BuildContext context,
          AsyncSnapshot<CategoriesResponse> snapshot,
        ) {
          final categories = snapshot.requireData.categories;
          if (_slug.isEmpty && categories.isNotEmpty) {
            _slug = categories[0].slug;
          }
          return Column(
            children: [
              _HomeHeader(
                tab: _tab,
                onTab: (i) {
                  setState(() {
                    _tab = i;
                    if (i == 1) _ensureWeek();
                  });
                },
                onSearch: _openSearch,
                categoryName: _categoryName(categories),
                onPickCategory: () => _pickCategory(categories),
                onPickSort: _pickSort,
                weekTypeName: _weekTypeName(),
                weekPeriodName: _weekPeriodName(),
                onPickWeekType: _pickWeekType,
                onPickWeekPeriod: _pickWeekPeriod,
              ),
              Expanded(
                child: _tab == 0
                    ? ComicPager(
                        key: Key("$_slug:$_sortBy"),
                        onPage: (int page) async {
                          final response =
                              await methods.comics(_slug, _sortBy, page);
                          return InnerComicPage(
                            total: response.total,
                            list: response.content,
                          );
                        },
                      )
                    : _weekFuture == null
                        ? const Center(child: CircularProgressIndicator())
                        : ContentBuilder<WeekData>(
                        key: _weekKey,
                        future: _weekFuture!,
                        onRefresh: () async {
                          setState(() {
                            _weekFuture = null;
                            _weekKey = UniqueKey();
                            _weekData = null;
                            _weekPeriodId = "";
                            _weekTypeId = "";
                            _ensureWeek();
                          });
                        },
                        successBuilder: (context, data) {
                          final week = data.requireData;
                          _weekData ??= week;
                          _applyWeekDefaults(week);
                          if (_weekPeriodId.isEmpty || _weekTypeId.isEmpty) {
                            return const Center(child: Text("每周必看暂无内容"));
                          }
                          return WeekContent(
                            data: week,
                            categoryId: _weekPeriodId,
                            typeId: _weekTypeId,
                            onPeriodChanged: (id) {
                              setState(() {
                                _weekPeriodId = id;
                              });
                            },
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  final int tab;
  final ValueChanged<int> onTab;
  final VoidCallback onSearch;
  final String categoryName;
  final VoidCallback onPickCategory;
  final VoidCallback onPickSort;
  final String weekTypeName;
  final String weekPeriodName;
  final VoidCallback onPickWeekType;
  final VoidCallback onPickWeekPeriod;

  const _HomeHeader({
    required this.tab,
    required this.onTab,
    required this.onSearch,
    required this.categoryName,
    required this.onPickCategory,
    required this.onPickSort,
    required this.weekTypeName,
    required this.weekPeriodName,
    required this.onPickWeekType,
    required this.onPickWeekPeriod,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
              child: GestureDetector(
                onTap: onSearch,
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search, size: 17, color: scheme.onSurfaceVariant),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "搜索漫画",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 46,
              child: Padding(
                padding: const EdgeInsets.only(left: 18, right: 8),
                child: Row(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _HomeTabs(
                        labels: const ["分类", "每周必看"],
                        index: tab,
                        onChanged: onTab,
                      ),
                    ),
                    const Spacer(),
                    const BrowserBottomSheetAction(),
                    if (tab == 0) ...[
                      IconButton(
                        onPressed: onPickSort,
                        icon: const Icon(Icons.sort),
                        tooltip: "排序",
                      ),
                      _HanLabel(
                        text: categoryName,
                        hans: 6,
                        onTap: onPickCategory,
                      ),
                    ] else ...[
                      _HanLabel(
                        text: weekTypeName,
                        hans: 3,
                        onTap: onPickWeekType,
                      ),
                      _HanLabel(
                        text: weekPeriodName,
                        hans: 7,
                        onTap: onPickWeekPeriod,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  const _HomeTabs({
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const fontSize = 14.5;
    const gap = 20.0;

    final scaler = MediaQuery.textScalerOf(context);
    const style = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      height: 1.2,
    );
    final widths = labels.map((l) {
      final tp = TextPainter(
        text: TextSpan(text: l, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      return tp.width;
    }).toList();
    double left = 0;
    for (var i = 0; i < index && i < widths.length; i++) {
      left += widths[i] + gap;
    }
    final barLeft =
        left + (widths.isEmpty ? 0 : widths[index.clamp(0, widths.length - 1)]) / 2 - 10;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < labels.length; i++)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: Padding(
                  padding: EdgeInsets.only(right: i == labels.length - 1 ? 0 : gap),
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 180),
                    style: style.copyWith(
                      color: i == index ? scheme.onSurface : scheme.onSurfaceVariant,
                    ),
                    child: Text(labels[i]),
                  ),
                ),
              ),
          ],
        ),
        AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          left: barLeft,
          bottom: -8,
          child: Container(
            width: 20,
            height: 3,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ],
    );
  }
}

class _HanLabel extends StatelessWidget {
  final String text;
  final int hans;
  final VoidCallback onTap;

  const _HanLabel({
    required this.text,
    required this.hans,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const fontSize = 13.0;
    final width = hans * MediaQuery.textScalerOf(context).scale(fontSize);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: width,
        height: 40,
        child: Center(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
