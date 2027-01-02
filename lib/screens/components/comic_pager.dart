import 'package:event/event.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jasmine/basic/commons.dart';
import 'package:jasmine/basic/log.dart';
import 'package:jasmine/basic/methods.dart';
import 'package:jasmine/configs/pager_controller_mode.dart';
import 'package:jasmine/configs/pager_view_mode.dart';
import 'package:jasmine/screens/comic_info_screen.dart';
import 'package:jasmine/screens/components/content_builder.dart';
import 'package:jasmine/screens/components/types.dart';

import '../../configs/is_pro.dart';
import 'comic_list.dart';
import 'floating_tab_bar.dart';
import 'pager_capsule.dart';
import 'text_tabs.dart';

const _noProMax = 5;

class ComicPager extends StatefulWidget {
  final Future<InnerComicPage> Function(int page) onPage;
  final List<ComicLongPressMenuItem>? longPressMenuItems;
  final List<Widget>? appendList;
  final bool selecting;
  final Set<int> selectedIds;
  final ValueChanged<ComicBasic>? onToggleSelect;
  final List<Widget>? trailing;

  const ComicPager(
      {required this.onPage,
      this.longPressMenuItems,
      this.appendList,
      this.selecting = false,
      this.selectedIds = const {},
      this.onToggleSelect,
      this.trailing,
      Key? key})
      : super(key: key);

  @override
  State<StatefulWidget> createState() => _ComicPagerState();
}

class _ComicPagerState extends State<ComicPager> {
  @override
  void initState() {
    currentPagerControllerModeEvent.subscribe(_setState);
    super.initState();
  }

  @override
  void dispose() {
    currentPagerControllerModeEvent.unsubscribe(_setState);
    super.dispose();
  }

  _setState(_) {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    switch (currentPagerControllerMode) {
      case PagerControllerMode.stream:
        return _StreamPager(
            onPage: widget.onPage,
            longPressMenuItems: widget.longPressMenuItems,
            appendList: widget.appendList,
            selecting: widget.selecting,
            selectedIds: widget.selectedIds,
            onToggleSelect: widget.onToggleSelect,
            trailing: widget.trailing);
      case PagerControllerMode.pager:
        return _PagerPager(
            onPage: widget.onPage,
            longPressMenuItems: widget.longPressMenuItems,
            appendList: widget.appendList,
            selecting: widget.selecting,
            selectedIds: widget.selectedIds,
            onToggleSelect: widget.onToggleSelect,
            trailing: widget.trailing);
    }
  }
}

class _StreamPager extends StatefulWidget {
  final Future<InnerComicPage> Function(int page) onPage;
  final List<ComicLongPressMenuItem>? longPressMenuItems;
  final List<Widget>? appendList;
  final bool selecting;
  final Set<int> selectedIds;
  final ValueChanged<ComicBasic>? onToggleSelect;
  final List<Widget>? trailing;

  const _StreamPager(
      {Key? key,
      required this.onPage,
      this.longPressMenuItems,
      this.appendList,
      this.selecting = false,
      this.selectedIds = const {},
      this.onToggleSelect,
      this.trailing})
      : super(key: key);

  @override
  State<StatefulWidget> createState() => _StreamPagerState();
}

class _StreamPagerState extends State<_StreamPager> {
  int _maxPage = 1;
  int _nextPage = 1;
  int _total = 0;

  bool get _noPro => !isPro && _nextPage > _noProMax;

  var _joining = false;
  var _joinSuccess = true;

  Future _join() async {
    try {
      setState(() {
        _joining = true;
      });
      var response = await widget.onPage(_nextPage);
      if (_nextPage == 1) {
        if (_redirectAid(response.redirectAid, context)) {
          return;
        }
        if (response.total == 0) {
          _maxPage = 1;
        } else {
          _maxPage = (response.total / response.list.length).ceil();
        }
        _total = response.total;
      }
      _nextPage++;
      _data.addAll(response.list);
      setState(() {
        _joinSuccess = true;
        _joining = false;
      });
    } catch (e, st) {
      debugPrient("$e\n$st");
      setState(() {
        _joinSuccess = false;
        _joining = false;
      });
    }
  }

  final List<ComicSimple> _data = [];
  late ScrollController _controller;
  final TextEditingController _textEditController = TextEditingController();

  _jumpPage() {
    if (_total == 0) {
      return;
    }
    if (!isPro) {
      defaultToast(context, "发电才能跳页哦~");
      return;
    }
    _textEditController.clear();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          content: Card(
            child: TextField(
              controller: _textEditController,
              decoration: const InputDecoration(
                labelText: "请输入页数：",
              ),
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'\d+')),
              ],
            ),
          ),
          actions: <Widget>[
            MaterialButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('取消'),
            ),
            MaterialButton(
              onPressed: () {
                Navigator.pop(context);
                var text = _textEditController.text;
                if (text.isEmpty || text.length > 7) {
                  return;
                }
                var num = int.parse(text);
                if (num == 0 || num > _maxPage) {
                  return;
                }
                _data.clear();
                _nextPage = num;
                _join();
              },
              child: const Text('确定'),
            ),
          ],
        );
      },
    );
  }

  @override
  void initState() {
    proEvent.subscribe(_setState);
    currentPagerViewModeEvent.subscribe(_replaceScrollController);
    _controller = ScrollController();
    _join();
    super.initState();
  }

  @override
  void dispose() {
    proEvent.unsubscribe(_setState);
    currentPagerViewModeEvent.unsubscribe(_replaceScrollController);
    _textEditController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _replaceScrollController(_) {
    final previous = _controller;
    _controller = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      previous.dispose();
    });
    if (mounted) {
      setState(() {});
    }
  }

  void _onScroll() {
    if (_joining || _nextPage > _maxPage || _noPro || !_controller.hasClients) {
      return;
    }
    final position = _controller.position;
    if (!position.hasPixels || !position.hasContentDimensions) {
      return;
    }
    if (position.pixels + 100 > position.maxScrollExtent) {
      _join();
    }
  }

  Widget? _buildLoadingCard() {
    if (_noPro) {
      return const NextPageCapsule(text: '$_noProMax页以上需要发电鸭');
    }
    if (_joining) {
      return const NextPageCapsule(text: '加载中', busy: true);
    }
    if (!_joinSuccess) {
      return NextPageCapsule(
        text: '出错, 点击重试',
        onTap: () {
          _join();
        },
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildPagerBar(),
        Expanded(
          child: ComicList(
            controller: _controller,
            onScroll: _onScroll,
            data: _data,
            appendList: _buildLoadingCard() != null
                ? [
                    _buildLoadingCard()!,
                    ...(widget.appendList ?? []),
                  ]
                : widget.appendList,
            longPressMenuItems: widget.longPressMenuItems,
            selecting: widget.selecting,
            selectedIds: widget.selectedIds,
            onToggleSelect: widget.onToggleSelect,
          ),
        ),
      ],
    );
  }

  Widget _buildPagerBar() {
    final trailing = widget.trailing;
    final label = GestureDetector(
      onTap: _jumpPage,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        height: 30,
        child: Row(
          mainAxisAlignment: trailing == null
              ? MainAxisAlignment.spaceBetween
              : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text("已加载 ${_nextPage - 1} / $_maxPage 页"),
            if (trailing == null)
              Text("已加载 ${_data.length} / $_total 项"),
          ],
        ),
      ),
    );
    return Container(
      padding: EdgeInsets.only(left: 10, right: trailing == null ? 10 : 0),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            width: .6,
            style: BorderStyle.solid,
            color: softDividerColor(context),
          ),
        ),
      ),
      child: trailing == null
          ? label
          : SizedBox(
              height: 44,
              child: Row(
                children: [
                  Expanded(child: label),
                  ...trailing,
                ],
              ),
            ),
    );
  }

  void _setState(EventArgs? args) {
    setState(() {});
  }
}

class _PagerPager extends StatefulWidget {
  final Future<InnerComicPage> Function(int page) onPage;
  final List<ComicLongPressMenuItem>? longPressMenuItems;
  final List<Widget>? appendList;
  final bool selecting;
  final Set<int> selectedIds;
  final ValueChanged<ComicBasic>? onToggleSelect;
  final List<Widget>? trailing;

  const _PagerPager(
      {Key? key,
      required this.onPage,
      this.longPressMenuItems,
      this.appendList,
      this.selecting = false,
      this.selectedIds = const {},
      this.onToggleSelect,
      this.trailing})
      : super(key: key);

  @override
  State<StatefulWidget> createState() => _PagerPagerState();
}

class _PagerPagerState extends State<_PagerPager> {
  final TextEditingController _textEditController =
      TextEditingController(text: '');
  late int _currentPage = 1;
  late int _maxPage = 1;
  late final List<ComicSimple> _data = [];
  late Future _pageFuture = _load();
  late Key _pageKey = UniqueKey();

  Future<dynamic> _load() async {
    var response = await widget.onPage(_currentPage);
    setState(() {
      if (_currentPage == 1) {
        if (_redirectAid(response.redirectAid, context)) {
          return;
        }
        if (response.total == 0) {
          _maxPage = 1;
        } else {
          _maxPage = (response.total / response.list.length).ceil();
        }
      }
      _data.clear();
      _data.addAll(response.list);
    });
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _textEditController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _pagerBar(),
        Expanded(
          child: ContentBuilder(
            key: _pageKey,
            future: _pageFuture,
            onRefresh: () async {
              setState(() {
                _pageFuture = _load();
                _pageKey = UniqueKey();
              });
            },
            successBuilder:
                (BuildContext context, AsyncSnapshot<dynamic> snapshot) {
              return ListView(
                padding: EdgeInsets.only(bottom: FloatingTabScope.of(context)),
                children: [
                  ComicList(
                    inScroll: true,
                    appendList: widget.appendList,
                    data: _data,
                    longPressMenuItems: widget.longPressMenuItems,
                    selecting: widget.selecting,
                    selectedIds: widget.selectedIds,
                    onToggleSelect: widget.onToggleSelect,
                  ),
                  if (widget.appendList == null || widget.appendList!.isEmpty)
                    NextPageCapsule(
                      text: '下一页',
                      enabled: _currentPage < _maxPage,
                      onTap: _goNextPage,
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _pagerBar() {
    final trailing = widget.trailing;
    final capsule = PagerCapsule(
      page: _currentPage,
      pages: _maxPage,
      quiet: true,
      divided: trailing == null,
      compact: trailing != null,
      onPrev: () {
        if (_currentPage > 1) {
          setState(() {
            _currentPage = _currentPage - 1;
            _pageFuture = _load();
            _pageKey = UniqueKey();
          });
        }
      },
      onNext: _goNextPage,
      onJump: _jumpPage,
    );
    if (trailing == null) {
      return capsule;
    }
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            width: .6,
            style: BorderStyle.solid,
            color: softDividerColor(context),
          ),
        ),
      ),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            Expanded(child: capsule),
            ...trailing,
          ],
        ),
      ),
    );
  }

  void _goNextPage() {
    if (_currentPage < _maxPage) {
      if (!isPro && _currentPage + 1 > _noProMax) {
        defaultToast(context, "$_noProMax页以上需要发电鸭");
        return;
      }
      setState(() {
        _currentPage = _currentPage + 1;
        _pageFuture = _load();
        _pageKey = UniqueKey();
      });
    }
  }

  void _jumpPage() {
    if (!isPro) {
      defaultToast(context, "发电才能跳页哦~");
      return;
    }
    _textEditController.clear();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          content: Card(
            child: TextField(
              controller: _textEditController,
              decoration: const InputDecoration(
                labelText: "请输入页数：",
              ),
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'\d+')),
              ],
            ),
          ),
          actions: <Widget>[
            MaterialButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('取消'),
            ),
            MaterialButton(
              onPressed: () {
                Navigator.pop(context);
                var text = _textEditController.text;
                if (text.isEmpty || text.length > 5) {
                  return;
                }
                var num = int.parse(text);
                if (num == 0 || num > _maxPage) {
                  return;
                }
                setState(() {
                  _currentPage = num;
                  _pageFuture = _load();
                  _pageKey = UniqueKey();
                });
              },
              child: const Text('确定'),
            ),
          ],
        );
      },
    );
  }
}

bool _redirectAid(int? redirectAid, BuildContext context) {
  if (redirectAid != null) {
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (BuildContext context) {
      return ComicInfoScreen(redirectAid, null);
    }));
    return true;
  }
  return false;
}
