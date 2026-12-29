import 'dart:async';
import 'dart:io';

import 'package:another_xlider/another_xlider.dart';
import 'package:event/event.dart';
import 'package:flutter/material.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:jasmine/basic/commons.dart';
import 'package:jasmine/basic/log.dart';
import 'package:jasmine/basic/methods.dart';
import 'package:jasmine/configs/content_convert.dart';
import 'package:jasmine/configs/image_upscale.dart';
import 'package:jasmine/configs/reader_controller_type.dart';
import 'package:jasmine/configs/drag_region_lock.dart';
import 'package:jasmine/configs/gesture_speed.dart';
import 'package:jasmine/configs/reader_direction.dart';
import 'package:jasmine/configs/reader_slider_position.dart';
import 'package:jasmine/configs/reader_type.dart';
import 'package:jasmine/configs/reader_side_inset.dart';
import 'package:jasmine/configs/reader_image_gap.dart';
import 'package:jasmine/configs/reader_wheel.dart';
import 'package:jasmine/configs/reader_zoom_scale.dart';
import 'package:jasmine/configs/two_page_direction.dart';
import 'package:jasmine/screens/components/content_error.dart';
import 'package:jasmine/screens/components/content_loading.dart';
import 'package:modal_bottom_sheet/modal_bottom_sheet.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:zoomable_positioned_list/zoomable_positioned_list.dart'
    as zoomable;

import '../configs/ignore_view_log.dart';
import '../configs/no_animation.dart';
import '../configs/volume_key_control.dart';
import 'components/images.dart';
import 'components/reader_wheel.dart';
import 'components/right_click_pop.dart';

class ComicReaderScreen extends StatefulWidget {
  final ComicBasic comic;
  final List<Series> series;
  final int chapterId;
  final int initRank;
  final Future<ChapterResponse> Function(int seriesId) loadChapter;
  final bool fullScreenOnInit;

  const ComicReaderScreen({
    Key? key,
    required this.comic,
    required this.series,
    required this.chapterId,
    required this.initRank,
    required this.loadChapter,
    this.fullScreenOnInit = false,
  }) : super(key: key);

  @override
  State<StatefulWidget> createState() => _ComicReaderScreenState();
}

class _ComicReaderScreenState extends State<ComicReaderScreen> {
  late ReaderType _readerType;
  late ReaderDirection _readerDirection;
  late Future<ChapterResponse> _chapterFuture;

  void _load() {
    setState(() {
      _readerType = currentReaderType;
      _readerDirection = currentReaderDirection;
      _chapterFuture = widget.loadChapter(widget.chapterId);
    });
  }

  @override
  void initState() {
    if (currentIgnoreVewLog()) {
      late Future<AlbumResponse> _albumFuture = methods.album(
        widget.comic.id,
      );
      _albumFuture.then((value) {
        methods.updateViewLog(
            widget.comic.id, widget.chapterId, widget.initRank);
      });
    } else {
      methods.updateViewLog(widget.comic.id, widget.chapterId, widget.initRank);
    }
    _load();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return rightClickPop(child: buildScreen(context), context: context);
  }

  Widget buildScreen(BuildContext context) {
    return FutureBuilder(
      future: _chapterFuture,
      builder: (BuildContext context, AsyncSnapshot<ChapterResponse> snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: ContentError(
              onRefresh: () async {
                setState(() {
                  _chapterFuture = methods.chapter(widget.chapterId);
                });
              },
              error: snapshot.error,
              stackTrace: snapshot.stackTrace,
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: AppBar(),
            body: const ContentLoading(),
          );
        }
        final chapter = snapshot.requireData;
        final screen = Scaffold(
          backgroundColor: Colors.black,
          body: _ComicReader(
            comicId: widget.comic.id,
            chapter: chapter,
            startIndex: widget.initRank,
            reload: (int index, bool fullScreen) async {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (BuildContext context) {
                  return ComicReaderScreen(
                    comic: widget.comic,
                    series: widget.series,
                    chapterId: widget.chapterId,
                    initRank: index,
                    loadChapter: widget.loadChapter,
                    fullScreenOnInit: fullScreen,
                  );
                }),
              );
            },
            onChangeEp: (int id, bool fullScreen) async {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (BuildContext context) {
                  return ComicReaderScreen(
                    comic: widget.comic,
                    series: widget.series,
                    chapterId: id,
                    initRank: 0,
                    loadChapter: widget.loadChapter,
                    fullScreenOnInit: fullScreen,
                  );
                }),
              );
            },
            readerType: _readerType,
            readerDirection: _readerDirection,
            fullScreenOnInit: widget.fullScreenOnInit,
          ),
        );
        return _readerKeyboardHolder(screen);
      },
    );
  }

  Widget _readerKeyboardHolder(Widget widget) {
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      widget = Focus(
        autofocus: true,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent) {
            if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
              _readerControllerEvent
                  .broadcast(_ReaderControllerEventArgs("UP"));
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
              _readerControllerEvent
                  .broadcast(_ReaderControllerEventArgs("DOWN"));
              return KeyEventResult.handled;
            }
          }
          return KeyEventResult.ignored;
        },
        child: widget,
      );
    }
    return widget;
  }
}

////////////////////////////////

// 仅支持安卓
// 监听后会拦截安卓手机音量键
// 仅最后一次监听生效
// event可能为DOWN/UP

var _volumeListenCount = 0;

void _onVolumeEvent(dynamic args) {
  _readerControllerEvent.broadcast(_ReaderControllerEventArgs("$args"));
}

EventChannel volumeButtonChannel = const EventChannel("volume_button");
StreamSubscription? volumeS;

void addVolumeListen() {
  _volumeListenCount++;
  if (_volumeListenCount == 1) {
    volumeS =
        volumeButtonChannel.receiveBroadcastStream().listen(_onVolumeEvent);
  }
}

void delVolumeListen() {
  _volumeListenCount--;
  if (_volumeListenCount == 0) {
    volumeS?.cancel();
  }
}

////////////////////////////////

Event<_ReaderControllerEventArgs> _readerControllerEvent =
    Event<_ReaderControllerEventArgs>();

class _ReaderControllerEventArgs extends EventArgs {
  final String key;

  _ReaderControllerEventArgs(this.key);
}

class _ComicReader extends StatefulWidget {
  final int comicId;
  final ChapterResponse chapter;
  final FutureOr Function(int, bool) reload;
  final FutureOr Function(int, bool) onChangeEp;
  final int startIndex;
  final ReaderType readerType;
  final ReaderDirection readerDirection;
  final bool fullScreenOnInit;

  const _ComicReader({
    required this.comicId,
    required this.chapter,
    required this.reload,
    required this.onChangeEp,
    required this.startIndex,
    required this.readerType,
    required this.readerDirection,
    required this.fullScreenOnInit,
    Key? key,
  }) : super(key: key);

  @override
  // ignore: no_logic_in_create_state
  State<StatefulWidget> createState() {
    switch (readerType) {
      case ReaderType.webtoon:
        return _ComicReaderWebToonState();
      case ReaderType.gallery:
        return _ComicReaderGalleryState();
      case ReaderType.webToonFreeZoom:
        return _ListViewReaderState();
      case ReaderType.twoPageGallery:
        return _TwoPageGalleryReaderState();
    }
  }
}

abstract class _ComicReaderState extends State<_ComicReader> {
  bool _sliderDragging = false;
  Widget _buildViewer();

  _needJumpTo(int pageIndex, bool animation);

  late bool _fullScreen;
  late int _current;
  late int _slider;
  List<int> _sortedSeriesIds = const <int>[];
  int? _nextEpId;

  void _rebuildSeriesCache() {
    if (widget.chapter.series.isEmpty) {
      _sortedSeriesIds = const <int>[];
      _nextEpId = null;
      return;
    }
    final entries = [...widget.chapter.series];
    entries.sort(
      (a, b) => int.parse(a.sort).compareTo(int.parse(b.sort)),
    );
    _sortedSeriesIds = entries.map((e) => e.id).toList(growable: false);
    final index = _sortedSeriesIds.indexOf(widget.chapter.id);
    if (index >= 0 && index < _sortedSeriesIds.length - 1) {
      _nextEpId = _sortedSeriesIds[index + 1];
    } else {
      _nextEpId = null;
    }
  }

  Future _onFullScreenChange(bool fullScreen) async {
    setState(() {
      if (Platform.isAndroid || Platform.isIOS) {
        if (fullScreen) {
          SystemChrome.setEnabledSystemUIMode(
            SystemUiMode.manual,
            overlays: [],
          );
        } else {
          SystemChrome.setEnabledSystemUIMode(
            SystemUiMode.edgeToEdge,
            overlays: SystemUiOverlay.values,
          );
        }
      }
      _fullScreen = fullScreen;
    });
  }

  void _onCurrentChange(int index) {
    if (index != _current) {
      setState(() {
        _current = index;
        _slider = index;
        var _ = methods.updateViewLog(
          widget.comicId,
          widget.chapter.id,
          index,
        ); // 在后台线程入库
      });
    }
  }

  @override
  void initState() {
    _fullScreen = widget.fullScreenOnInit;
    if (_fullScreen) {
      if (Platform.isAndroid || Platform.isIOS) {
        SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.edgeToEdge,
          overlays: SystemUiOverlay.values,
        );
      }
    }
    _current = widget.startIndex;
    _slider = widget.startIndex;
    _readerControllerEvent.subscribe(_onPageControl);
    if (currentVolumeKeyControl()) {
      addVolumeListen();
    }
    _rebuildSeriesCache();
    readerSideInsetListenable.addListener(_onSideInsetChanged);
    readerImageGapListenable.addListener(_onSideInsetChanged);
    super.initState();
  }

  void _onSideInsetChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant _ComicReader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.chapter, widget.chapter)) {
      _rebuildSeriesCache();
    }
  }

  @override
  void dispose() {
    readerSideInsetListenable.removeListener(_onSideInsetChanged);
    readerImageGapListenable.removeListener(_onSideInsetChanged);
    _readerControllerEvent.unsubscribe(_onPageControl);
    if (currentVolumeKeyControl()) {
      delVolumeListen();
    }
    if (Platform.isAndroid || Platform.isIOS) {
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.edgeToEdge,
        overlays: SystemUiOverlay.values,
      );
    }
    super.dispose();
  }

  void _onPageControl(_ReaderControllerEventArgs? args) {
    if (args != null) {
      var event = args.key;
      switch (event) {
        case "UP":
          if (_current > 0) {
            _needJumpTo(_current - 1, !currentNoAnimation());
          }
          break;
        case "DOWN":
          if (_current < widget.chapter.images.length - 1) {
            _needJumpTo(_current + 1, !currentNoAnimation());
          }
          break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    noteUpscaleView(context);
    switch (currentReaderControllerType) {
      // 按钮
      case ReaderControllerType.controller:
        return Stack(
          children: [
            _buildViewer(),
            if (_sliderDragging) _sliderDraggingText(),
            _buildBar(_buildFullScreenControllerStackItem()),
          ],
        );
      case ReaderControllerType.touchOnce:
        return Stack(
          children: [
            _buildTouchOnceControllerAction(_buildViewer()),
            if (_sliderDragging) _sliderDraggingText(),
            _buildBar(null),
          ],
        );
      case ReaderControllerType.touchDouble:
        return Stack(
          children: [
            _buildTouchDoubleControllerAction(_buildViewer()),
            if (_sliderDragging) _sliderDraggingText(),
            _buildBar(null),
          ],
        );
      case ReaderControllerType.touchDoubleOnceNext:
        return Stack(
          children: [
            _buildTouchDoubleOnceNextControllerAction(_buildViewer()),
            if (_sliderDragging) _sliderDraggingText(),
            _buildBar(null),
          ],
        );
      case ReaderControllerType.threeArea:
        return Stack(
          children: [
            _buildViewer(),
            if (_sliderDragging) _sliderDraggingText(),
            _buildBar(_buildThreeAreaControllerAction()),
          ],
        );
    }
  }

  Widget _sliderDraggingText() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0x88000000),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          "${_slider + 1} / ${widget.chapter.images.length}",
          style: const TextStyle(
            color: Colors.white,
            fontSize: 30,
          ),
        ),
      ),
    );
  }

  Widget _buildFullScreenControllerStackItem() {
    if (currentReaderSliderPosition == ReaderSliderPosition.bottom &&
        !_fullScreen) {
      return Container();
    }
    if (ReaderSliderPosition.right == currentReaderSliderPosition) {
      return SafeArea(
        child: Align(
          alignment: Alignment.bottomRight,
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding:
                  const EdgeInsets.only(left: 10, right: 10, top: 4, bottom: 4),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: const BoxDecoration(
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(10),
                  bottomLeft: Radius.circular(10),
                ),
                color: Color(0x88000000),
              ),
              child: GestureDetector(
                onTap: () {
                  _onFullScreenChange(!_fullScreen);
                },
                child: Icon(
                  _fullScreen
                      ? Icons.fullscreen_exit
                      : Icons.fullscreen_outlined,
                  size: 30,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return SafeArea(
        child: Align(
      alignment: Alignment.bottomLeft,
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding:
              const EdgeInsets.only(left: 10, right: 10, top: 4, bottom: 4),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.only(
              topRight: Radius.circular(10),
              bottomRight: Radius.circular(10),
            ),
            color: Color(0x88000000),
          ),
          child: GestureDetector(
            onTap: () {
              _onFullScreenChange(!_fullScreen);
            },
            child: Icon(
              _fullScreen ? Icons.fullscreen_exit : Icons.fullscreen_outlined,
              size: 30,
              color: Colors.white,
            ),
          ),
        ),
      ),
    ));
  }

  Widget _buildTouchOnceControllerAction(Widget child) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        _onFullScreenChange(!_fullScreen);
      },
      child: child,
    );
  }

  Widget _buildTouchDoubleControllerAction(Widget child) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onDoubleTap: () {
        _onFullScreenChange(!_fullScreen);
      },
      child: child,
    );
  }

  Widget _buildTouchDoubleOnceNextControllerAction(Widget child) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        _readerControllerEvent.broadcast(_ReaderControllerEventArgs("DOWN"));
      },
      onDoubleTap: () {
        _onFullScreenChange(!_fullScreen);
      },
      child: child,
    );
  }

  Widget _buildThreeAreaControllerAction() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        var up = Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              _readerControllerEvent
                  .broadcast(_ReaderControllerEventArgs("UP"));
            },
            child: Container(),
          ),
        );
        var down = Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              _readerControllerEvent
                  .broadcast(_ReaderControllerEventArgs("DOWN"));
            },
            child: Container(),
          ),
        );
        var fullScreen = Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => _onFullScreenChange(!_fullScreen),
            child: Container(),
          ),
        );
        late Widget child;
        switch (currentReaderDirection) {
          case ReaderDirection.topToBottom:
            child = Column(children: [
              up,
              fullScreen,
              down,
            ]);
            break;
          case ReaderDirection.leftToRight:
            child = Row(children: [
              up,
              fullScreen,
              down,
            ]);
            break;
          case ReaderDirection.rightToLeft:
            child = Row(children: [
              down,
              fullScreen,
              up,
            ]);
            break;
        }
        return SizedBox(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          child: child,
        );
      },
    );
  }

  Widget _buildBar(Widget? child) {
    switch (currentReaderSliderPosition) {
      case ReaderSliderPosition.bottom:
        return Column(
          children: [
            _buildAppBar(),
            Expanded(child: child ?? Container()),
            _fullScreen
                ? Container()
                : Container(
                    height: 45,
                    color: const Color(0x88000000),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(width: 15),
                        IconButton(
                          icon: const Icon(Icons.fullscreen),
                          color: Colors.white,
                          onPressed: () {
                            _onFullScreenChange(!_fullScreen);
                          },
                        ),
                        Container(width: 10),
                        Expanded(
                          child: _buildSliderBottom(),
                        ),
                        Container(width: 10),
                        IconButton(
                          icon: const Icon(Icons.skip_next_outlined),
                          color: Colors.white,
                          onPressed: _onNextAction,
                        ),
                        Container(width: 15),
                      ],
                    ),
                  ),
            _fullScreen
                ? Container()
                : Container(
                    color: const Color(0x88000000),
                    child: SafeArea(
                      top: false,
                      child: Container(),
                    ),
                  ),
          ],
        );
      case ReaderSliderPosition.right:
        return Column(
          children: [
            _buildAppBar(),
            Expanded(
              child: Stack(
                children: [
                  ...child == null ? [] : [child],
                  _buildSliderRight(),
                ],
              ),
            ),
          ],
        );
      case ReaderSliderPosition.left:
        return Column(
          children: [
            _buildAppBar(),
            Expanded(
              child: Stack(
                children: [
                  ...child == null ? [] : [child],
                  _buildSliderLeft(),
                ],
              ),
            ),
          ],
        );
    }
  }

  Widget _buildAppBar() => _fullScreen
      ? Container()
      : AppBar(
          title: CcText(widget.chapter.name),
          actions: [
            IconButton(
              onPressed: _onChooseEp,
              icon: const Icon(Icons.menu_open),
            ),
            IconButton(
              onPressed: _onMoreSetting,
              icon: const Icon(Icons.more_horiz),
            ),
          ],
        );

  Widget _buildSliderBottom() {
    return Column(
      children: [
        Expanded(child: Container()),
        SizedBox(
          height: 25,
          child: _buildSliderWidget(Axis.horizontal),
        ),
        Expanded(child: Container()),
      ],
    );
  }

  Widget _buildSliderLeft() => _fullScreen
      ? Container()
      : Align(
          alignment: Alignment.centerLeft,
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 35,
              height: 300,
              decoration: const BoxDecoration(
                color: Color(0x66000000),
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(10),
                  bottomRight: Radius.circular(10),
                ),
              ),
              padding:
                  const EdgeInsets.only(top: 10, bottom: 10, left: 6, right: 5),
              child: Center(
                child: _buildSliderWidget(Axis.vertical),
              ),
            ),
          ),
        );

  Widget _buildSliderRight() => _fullScreen
      ? Container()
      : Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 35,
              height: 300,
              decoration: const BoxDecoration(
                color: Color(0x66000000),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(10),
                  bottomLeft: Radius.circular(10),
                ),
              ),
              padding:
                  const EdgeInsets.only(top: 10, bottom: 10, left: 5, right: 6),
              child: Center(
                child: _buildSliderWidget(Axis.vertical),
              ),
            ),
          ),
        );

  Widget _buildSliderWidget(Axis axis) {
    return FlutterSlider(
      axis: axis,
      values: [_slider.toDouble()],
      min: 0,
      max: (widget.chapter.images.length - 1).toDouble(),
      onDragging: (handlerIndex, lowerValue, upperValue) {
        setState(() {
          _slider = (lowerValue.toInt());
        });
      },
      onDragCompleted: (handlerIndex, lowerValue, upperValue) {
        setState(() {
          _sliderDragging = false;
        });
        _slider = (lowerValue.toInt());
        if (_slider != _current) {
          _needJumpTo(_slider, false);
        }
      },
      onDragStarted: (handlerIndex, lowerValue, upperValue) {
        setState(() {
          _sliderDragging = true;
        });
      },
      trackBar: FlutterSliderTrackBar(
        inactiveTrackBar: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.grey.shade300,
        ),
        activeTrackBar: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          color: Theme.of(context).colorScheme.secondary,
        ),
      ),
      step: const FlutterSliderStep(
        step: 1,
        isPercentRange: false,
      ),
      tooltip: FlutterSliderTooltip(disabled: true),
    );
  }

  Future _onChooseEp() async {
    showMaterialModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xAA000000),
      builder: (context) {
        return SizedBox(
          height: MediaQuery.of(context).size.height * (.45),
          child: _EpChooser(widget.chapter, widget.onChangeEp),
        );
      },
    );
  }

  //
  _onMoreSetting() async {
    final openedDirection = currentReaderDirection;
    final openedType = currentReaderType;
    await showMaterialModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xAA000000),
      builder: (context) {
        return SizedBox(
          height: MediaQuery.of(context).size.height * .45,
          child: _SettingPanel(),
        );
      },
    );
    if (!mounted) return;
    if (openedDirection != currentReaderDirection ||
        openedType != currentReaderType) {
      widget.reload(_current, _fullScreen);
      return;
    }
    setState(() {});
  }

  //
  double _appBarHeight() {
    return Scaffold.of(context).appBarMaxHeight ?? 0;
  }

  double _bottomBarHeight() {
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      if (widget.readerType == ReaderType.webtoon ||
          widget.readerType == ReaderType.webToonFreeZoom) {
        if (widget.readerDirection == ReaderDirection.leftToRight ||
            widget.readerDirection == ReaderDirection.rightToLeft) {
          return 0;
        }
      }
    }
    return 45;
  }

  /// WebToon 列表间距：竖向保留原有首尾留白，横向铺满整个容器。
  EdgeInsets _webToonPadding(bool vertical) => vertical
      ? EdgeInsets.only(top: _appBarHeight(), bottom: 130)
      : EdgeInsets.zero;

  /// 横向 WebToon 的图片高度，只扣除用户设置的两侧留白。
  double _webToonHorizontalHeight(BoxConstraints constraints) =>
      readerSideFrame(
        verticalReader: false,
        viewport: Size(constraints.maxWidth, constraints.maxHeight),
      ).fit(constraints.maxHeight);

  bool _fullscreenController() {
    switch (currentReaderControllerType) {
      case ReaderControllerType.touchOnce:
        return false;
      case ReaderControllerType.controller:
        return false;
      case ReaderControllerType.touchDouble:
        return false;
      case ReaderControllerType.touchDoubleOnceNext:
        return false;
      case ReaderControllerType.threeArea:
        return true;
    }
  }

  bool _hasNextEp() {
    return _nextEpId != null;
  }

  void _onNextAction() {
    final nextId = _nextEpId;
    if (nextId == null) {
      defaultToast(context, "已经到头了");
      return;
    }
    widget.onChangeEp(nextId, _fullScreen);
  }

  double _wheelViewport() {
    final size = MediaQuery.sizeOf(context);
    if (widget.readerDirection == ReaderDirection.topToBottom) {
      return size.height;
    }
    return size.width;
  }

  ReaderWheel _newListWheel({
    required zoomable.ItemScrollController itemScrollController,
    required zoomable.ScrollOffsetController scrollOffsetController,
    required int lastIndex,
  }) {
    return ReaderWheel(
      turnPage: (direction) {
        if (!itemScrollController.isAttached) return Future.value();
        final index = (_current + direction).clamp(0, lastIndex);
        if (index == _current) return Future.value();
        if (readerWheelNoAnimation()) {
          itemScrollController.jumpTo(index: index);
          return Future.value();
        }
        return itemScrollController.scrollTo(
          index: index,
          duration: const Duration(milliseconds: 400),
        );
      },
      readOffset: () => scrollOffsetController.pixels,
      jumpOffset: scrollOffsetController.jumpTo,
      viewport: _wheelViewport,
      limits: () {
        if (!scrollOffsetController.hasClients) return null;
        final min = scrollOffsetController.minScrollExtent;
        if (min == null) return null;
        return ReaderWheelRange(min, scrollOffsetController.maxScrollExtent);
      },
      pageMode: () => readerWheelMode == ReaderWheelMode.page,
      eventsPerPage: () => readerWheelEventsPerPage,
      stepFraction: () => readerWheelStepFraction,
      noAnimation: readerWheelNoAnimation,
    );
  }

  ReaderWheel _newPageWheel(Future<void> Function(int direction) turnPage) {
    return ReaderWheel(
      turnPage: turnPage,
      readOffset: () => null,
      jumpOffset: (_) {},
      viewport: () => 0,
      limits: () => null,
      pageMode: () => true,
      eventsPerPage: () => readerWheelEventsPerPage,
      stepFraction: () => readerWheelStepFraction,
      noAnimation: readerWheelNoAnimation,
    );
  }
}

class _EpChooser extends StatefulWidget {
  final ChapterResponse chapter;
  final FutureOr Function(int, bool) onChangeEp;

  const _EpChooser(this.chapter, this.onChangeEp);

  @override
  State<StatefulWidget> createState() => _EpChooserState();
}

class _EpChooserState extends State<_EpChooser> {
  @override
  Widget build(BuildContext context) {
    if (widget.chapter.series.isEmpty) {
      return const Center(
        child: Text("无章节可选择", style: TextStyle(color: Colors.white)),
      );
    }

    var entries = [...widget.chapter.series];
    entries.sort(
      (a, b) => int.parse(a.sort).compareTo(int.parse(b.sort)),
    );
    var widgets = [
      Container(height: 20),
      ...entries.map((e) {
        return Container(
          margin: const EdgeInsets.only(left: 15, right: 15, top: 5, bottom: 5),
          decoration: BoxDecoration(
            color:
                widget.chapter.id == e.id ? Colors.grey.withAlpha(100) : null,
            border: Border.all(
              color: const Color(0xff484c60),
              style: BorderStyle.solid,
              width: .5,
            ),
          ),
          child: MaterialButton(
            onPressed: () {
              Navigator.of(context).pop();
              widget.onChangeEp(e.id, false);
            },
            textColor: Colors.white,
            child: Text(e.sort + (e.name == "" ? "" : (" - ${e.name}"))),
          ),
        );
      })
    ];
    final index = entries.map((e) => e.id).toList().indexOf(widget.chapter.id);
    return ScrollablePositionedList.builder(
      initialScrollIndex: index < 2 ? 0 : index - 2,
      itemCount: widgets.length,
      itemBuilder: (BuildContext context, int index) => widgets[index],
    );
  }
}

class _SettingPanel extends StatefulWidget {
  @override
  State<StatefulWidget> createState() => _SettingPanelState();
}

class _SettingPanelState extends State<_SettingPanel> {
  @override
  Widget build(BuildContext context) {
    final insetMax =
        readerSideInsetMode == ReaderSideInsetMode.percent ? 30.0 : 160.0;
    final insetDivisions =
        readerSideInsetMode == ReaderSideInsetMode.percent ? 30 : 160;
    return ListView(
      padding: const EdgeInsets.all(15),
      children: [
        _chooseTile(
          icon: Icons.crop_sharp,
          title: "阅读方向",
          value: readerDirectionName(currentReaderDirection, context),
          onTap: () async {
            await chooseReaderDirection(context);
            setState(() {});
          },
        ),
        _chooseTile(
          icon: Icons.view_day_outlined,
          title: "阅读模式",
          value: readerTypeName(currentReaderType, context),
          onTap: () async {
            await chooseReaderType(context);
            setState(() {});
          },
        ),
        _chooseTile(
          icon: Icons.control_camera_outlined,
          title: "控制器",
          value: currentReaderControllerTypeName(),
          onTap: () async {
            await chooseReaderControllerType(context);
            setState(() {});
          },
        ),
        ...imageUpscaleTiles(context, setState, reader: true),
        _chooseTile(
          icon: Icons.straighten_sharp,
          title: "进度条位置",
          value: currentReaderSliderPositionName,
          onTap: () async {
            await chooseReaderSliderPosition(context);
            setState(() {});
          },
        ),
        if (currentReaderType == ReaderType.twoPageGallery)
          _chooseTile(
            icon: Icons.chrome_reader_mode,
            title: "双页阅读器方向",
            value: twoPageDirectionName(currentTwoPageDirection, context),
            onTap: () async {
              await chooseTwoPageDirection(context);
              setState(() {});
            },
          ),
        const Divider(color: Colors.white24),
        _chooseTile(
          icon: Icons.mouse,
          title: "滚轮翻页方式",
          value: readerWheelModeName(),
          onTap: () async {
            await chooseReaderWheelMode(context);
            setState(() {});
          },
        ),
        _sliderTile(
          icon: Icons.unfold_more,
          title: "滚轮翻一页所需次数",
          valueLabel: "$readerWheelEventsPerPage",
          min: 1,
          max: 4,
          divisions: 3,
          value: readerWheelEventsPerPage.toDouble(),
          onChanged: (v) async {
            await setReaderWheelEventsPerPage(v.round());
            setState(() {});
          },
        ),
        _sliderTile(
          icon: Icons.swap_vert,
          title: "滚轮每次滚动距离",
          valueLabel: "$readerWheelStepPercent%",
          min: 10,
          max: 100,
          divisions: 90,
          value: readerWheelStepPercent.toDouble(),
          onChanged: (v) async {
            await setReaderWheelStepPercent(v.round());
            setState(() {});
          },
        ),
        _switchTile(
          icon: Icons.animation,
          title: "取消滚轮翻页动画",
          value: readerWheelNoAnimation(),
          onChanged: (v) async {
            await setReaderWheelNoAnimation(v);
            setState(() {});
          },
        ),
        const Divider(color: Colors.white24),
        _chooseTile(
          icon: Icons.space_bar,
          title: "两侧留白方式",
          value: readerSideInsetModeName(),
          onTap: () async {
            await chooseReaderSideInsetMode(context);
            setState(() {});
          },
        ),
        _sliderTile(
          icon: Icons.stay_current_portrait,
          title: "竖屏留白",
          valueLabel: readerSideInsetValueLabel(readerSideInsetPortrait),
          min: 0,
          max: insetMax,
          divisions: insetDivisions,
          value: readerSideInsetPortrait.clamp(0, insetMax).toDouble(),
          onChanged: (v) async {
            await setReaderSideInsetPortrait(v.roundToDouble());
            setState(() {});
          },
        ),
        _sliderTile(
          icon: Icons.stay_current_landscape,
          title: "横屏留白",
          valueLabel: readerSideInsetValueLabel(readerSideInsetLandscape),
          min: 0,
          max: insetMax,
          divisions: insetDivisions,
          value: readerSideInsetLandscape.clamp(0, insetMax).toDouble(),
          onChanged: (v) async {
            await setReaderSideInsetLandscape(v.roundToDouble());
            setState(() {});
          },
        ),
        _chooseTile(
          icon: Icons.format_line_spacing,
          title: "图片间距方式",
          value: readerImageGapModeName(),
          onTap: () async {
            await chooseReaderImageGapMode(context);
            setState(() {});
          },
        ),
        _sliderTile(
          icon: Icons.expand,
          title: "图片间距",
          valueLabel: readerImageGapValueLabel(readerImageGap),
          min: 0,
          max: readerImageGapMax,
          divisions: readerImageGapMax.toInt(),
          value: readerImageGap.clamp(0, readerImageGapMax).toDouble(),
          onChanged: (value) async {
            await setReaderImageGap(value.roundToDouble());
            setState(() {});
          },
        ),
        _sliderTile(
          icon: Icons.zoom_out_map,
          title: "缩小最小倍数",
          valueLabel: "${readerZoomMinScale.toStringAsFixed(1)}x",
          min: 0.2,
          max: 1.0,
          divisions: 8,
          value: readerZoomMinScale.clamp(0.2, 1.0).toDouble(),
          onChanged: (v) async {
            await setReaderZoomMinScale(v);
            setState(() {});
          },
        ),
        _sliderTile(
          icon: Icons.zoom_in,
          title: "放大最大倍数",
          valueLabel: "${readerZoomMaxScale.toStringAsFixed(1)}x",
          min: 1.0,
          max: 30.0,
          divisions: 58,
          value: readerZoomMaxScale.clamp(1.0, 30.0).toDouble(),
          onChanged: (v) async {
            await setReaderZoomMaxScale(v);
            setState(() {});
          },
        ),
        _sliderTile(
          icon: Icons.touch_app,
          title: "双击放大倍数",
          valueLabel: "${readerZoomDoubleTapScale.toStringAsFixed(1)}x",
          min: 1.2,
          max: 5.0,
          divisions: 38,
          value: readerZoomDoubleTapScale.clamp(1.2, 5.0).toDouble(),
          onChanged: (v) async {
            await setReaderZoomDoubleTapScale(v);
            setState(() {});
          },
        ),
        _switchTile(
          icon: Icons.border_inner,
          title: "拖拽区域锁定",
          value: currentDragRegionLock(),
          onChanged: (v) async {
            await setDragRegionLock(v);
            setState(() {});
          },
        ),
        _sliderTile(
          icon: Icons.speed,
          title: "手势速度",
          valueLabel: "${currentGestureSpeed().toStringAsFixed(1)}x",
          min: 0.2,
          max: 3.0,
          divisions: 28,
          value: currentGestureSpeed().clamp(0.2, 3.0).toDouble(),
          onChanged: (v) async {
            await setGestureSpeed(v);
            setState(() {});
          },
        ),
        const Divider(color: Colors.white24),
        _switchTile(
          icon: Icons.access_time_filled_outlined,
          title: "取消键盘或音量翻页动画",
          value: currentNoAnimation(),
          onChanged: (v) async {
            await setNoAnimation(v);
            setState(() {});
          },
        ),
      ],
    );
  }

  Widget _chooseTile({
    required IconData icon,
    required String title,
    required String value,
    required FutureOr<void> Function() onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.white),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 100),
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70),
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, color: Colors.white70),
        ],
      ),
      onTap: () async => await onTap(),
    );
  }

  Widget _switchTile({
    required IconData icon,
    required String title,
    required bool value,
    required FutureOr<void> Function(bool) onChanged,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.white),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      trailing: Switch(
        value: value,
        onChanged: (v) async => await onChanged(v),
        activeThumbColor: Theme.of(context).colorScheme.secondary,
      ),
    );
  }

  Widget _sliderTile({
    required IconData icon,
    required String title,
    required String valueLabel,
    required double min,
    required double max,
    required int divisions,
    required double value,
    required FutureOr<void> Function(double) onChanged,
  }) {
    return ListTile(
      leading: Icon(icon, color: Colors.white),
      title: Text(title, style: const TextStyle(color: Colors.white)),
      subtitle: Row(
        children: [
          Expanded(
            child: Slider(
              min: min,
              max: max,
              divisions: divisions,
              value: value,
              onChanged: (v) async => await onChanged(v),
            ),
          ),
          SizedBox(
            width: 72,
            child: Text(
              valueLabel,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _ComicReaderWebToonState extends _ComicReaderState {
  var _controllerTime = DateTime.now().millisecondsSinceEpoch + 400;
  late final List<Size?> _trueSizes = [];
  late final zoomable.ItemScrollController _itemScrollController;
  late final zoomable.ItemPositionsListener _itemPositionsListener;
  late final zoomable.ScrollOffsetController _scrollOffsetController;
  late final ReaderWheel _wheel;

  @override
  void initState() {
    for (final _ in widget.chapter.images) {
      _trueSizes.add(null);
    }
    _itemScrollController = zoomable.ItemScrollController();
    _scrollOffsetController = zoomable.ScrollOffsetController();
    _itemPositionsListener = zoomable.ItemPositionsListener.create();
    _itemPositionsListener.itemPositions.addListener(_onListCurrentChange);
    _wheel = _newListWheel(
      itemScrollController: _itemScrollController,
      scrollOffsetController: _scrollOffsetController,
      lastIndex: widget.chapter.images.length - 1,
    );
    super.initState();
  }

  @override
  void dispose() {
    _wheel.dispose();
    _itemPositionsListener.itemPositions.removeListener(_onListCurrentChange);
    super.dispose();
  }

  void _onListCurrentChange() {
    final to =
        _findFirstVisibleIndex(_itemPositionsListener.itemPositions.value);
    // 包含一个下一章, 假设5张图片 0,1,2,3,4 length=5, 下一章=5
    if (to != null && to >= 0 && to < widget.chapter.images.length) {
      super._onCurrentChange(to);
    }
  }

  int? _findFirstVisibleIndex(Iterable<zoomable.ItemPosition> positions) {
    final visible = positions
        .where((p) => p.itemTrailingEdge > 0 && p.itemLeadingEdge < 1)
        .toList();
    if (visible.isEmpty) return null;
    visible.sort((a, b) => a.index.compareTo(b.index));
    return visible.first.index;
  }

  @override
  void _needJumpTo(int index, bool animation) {
    if (animation) {
      if (DateTime.now().millisecondsSinceEpoch < _controllerTime) {
        return;
      }
      _controllerTime = DateTime.now().millisecondsSinceEpoch + 400;
      _itemScrollController.scrollTo(
        index: index, // 减1 当前position 再减少1 前一个
        duration: const Duration(milliseconds: 400),
      );
    } else {
      _itemScrollController.jumpTo(
        index: index,
      );
    }
  }

  @override
  Widget _buildViewer() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.black,
      ),
      child: _buildList(),
    );
  }

  Widget _buildList() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // reload _images size
        List<Widget> _images = [];
        for (var index = 0; index < widget.chapter.images.length; index++) {
          late Size renderSize;
          if (_trueSizes[index] != null) {
            if (widget.readerDirection == ReaderDirection.topToBottom) {
              final contentWidth = readerSideFrame(
                verticalReader: true,
                viewport: Size(constraints.maxWidth, constraints.maxHeight),
              ).fit(constraints.maxWidth);
              renderSize = Size(
                contentWidth,
                contentWidth *
                    _trueSizes[index]!.height /
                    _trueSizes[index]!.width,
              );
            } else {
              final maxHeight = _webToonHorizontalHeight(constraints);
              renderSize = Size(
                maxHeight *
                    _trueSizes[index]!.width /
                    _trueSizes[index]!.height,
                maxHeight,
              );
            }
          } else {
            if (widget.readerDirection == ReaderDirection.topToBottom) {
              final contentWidth = readerSideFrame(
                verticalReader: true,
                viewport: Size(constraints.maxWidth, constraints.maxHeight),
              ).fit(constraints.maxWidth);
              renderSize = Size(contentWidth, contentWidth / 2);
            } else {
              // ReaderDirection.LEFT_TO_RIGHT
              // ReaderDirection.RIGHT_TO_LEFT
              renderSize = Size(
                constraints.maxWidth / 2,
                _webToonHorizontalHeight(constraints),
              );
            }
          }
          var currentIndex = index;
          onTrueSize(Size size) {
            if (_trueSizes[currentIndex] == size) return;
            setState(() {
              _trueSizes[currentIndex] = size;
            });
          }

          final imageName = widget.chapter.images[index];
          _images.add(
            JMPageImage(
              widget.chapter.id,
              imageName,
              key: ValueKey('${widget.chapter.id}\n$imageName'),
              width: renderSize.width,
              height: renderSize.height,
              onTrueSize: onTrueSize,
            ),
          );
        }
        return zoomable.ZoomablePositionedList.separated(
          enableZoom: false,
          onPointerScroll: _wheel.onScroll,
          scrollOffsetController: _scrollOffsetController,
          initialScrollIndex: widget.startIndex,
          scrollDirection: widget.readerDirection == ReaderDirection.topToBottom
              ? Axis.vertical
              : Axis.horizontal,
          reverse: widget.readerDirection == ReaderDirection.rightToLeft,
          padding: _webToonPadding(
              widget.readerDirection == ReaderDirection.topToBottom),
          separatorBuilder: (context, index) => readerImageGapSeparator(
            index: index,
            imageCount: _images.length,
            gap: readerImageGapOf(constraints, verticalReader: widget.readerDirection == ReaderDirection.topToBottom),
            verticalReader: widget.readerDirection == ReaderDirection.topToBottom,
          ),
          itemScrollController: _itemScrollController,
          itemPositionsListener: _itemPositionsListener,
          itemCount: widget.chapter.images.length + 1,
          itemBuilder: (BuildContext context, int index) {
            if (widget.chapter.images.length == index) {
              return _buildNextEp();
            }
            return readerSideFrame(
              verticalReader:
                  widget.readerDirection == ReaderDirection.topToBottom,
              viewport: Size(constraints.maxWidth, constraints.maxHeight),
            ).place(_images[index]);
          },
        );
      },
    );
  }

  Widget _buildNextEp() {
    if (super._fullscreenController()) {
      return Container();
    }
    return Container(
      color: Colors.transparent,
      padding: const EdgeInsets.all(20),
      child: MaterialButton(
        onPressed: () {
          if (super._hasNextEp()) {
            super._onNextAction();
          } else {
            Navigator.of(context).pop();
          }
        },
        textColor: Colors.white,
        child: Container(
          padding: const EdgeInsets.only(top: 40, bottom: 40),
          child: Text(super._hasNextEp() ? '下一章' : '结束阅读'),
        ),
      ),
    );
  }
}

class _ComicReaderGalleryState extends _ComicReaderState {
  late PageController _pageController;
  final Map<int, int> _reloadKeys = {}; // 跟踪每个页面的重新加载次数
  late final ReaderWheel _wheel;
  PhotoViewScaleState _wheelScale = PhotoViewScaleState.initial;

  bool get _wheelPageEnabled =>
      _wheelScale == PhotoViewScaleState.initial ||
      _wheelScale == PhotoViewScaleState.zoomedOut;

  @override
  void initState() {
    _pageController = PageController(initialPage: widget.startIndex);
    _wheel = _newPageWheel(_wheelTurn);
    super.initState();
    _preloadJump(widget.startIndex, init: true);
  }

  Future<void> _wheelTurn(int direction) {
    if (!_pageController.hasClients) return Future.value();
    final current = _pageController.page?.round() ?? _current;
    final last = widget.chapter.images.length - 1;
    if (last < 0) return Future.value();
    final index = (current + direction).clamp(0, last);
    if (index == current) return Future.value();
    if (readerWheelNoAnimation()) {
      _pageController.jumpToPage(index);
      _preloadJump(index);
      return Future.value();
    }
    return _pageController
        .animateToPage(
          index,
          duration: const Duration(milliseconds: 400),
          curve: Curves.ease,
        )
        .then((_) => _preloadJump(index));
  }

  /// `download` 为 false 时保留原图，只重新处理。
  void _reloadImage(int index, {bool download = true}) async {
    if (mounted) {
      final oldProvider =
          PageImageProvider(widget.chapter.id, widget.chapter.images[index]);
      await oldProvider.evict();
      if (download) {
        await methods.deleteJmPageImageCache(
          widget.chapter.id,
          widget.chapter.images[index],
        );
      }
      debugPrient("evict ${widget.chapter.images[index]}");
      if (!mounted) {
        return;
      }
      setState(() {
        _reloadKeys[index] = (_reloadKeys[index] ?? 0) + 1;
      });
    }
  }

  Widget _buildGallery() {
    return PhotoViewGallery.builder(
      scrollDirection: widget.readerDirection == ReaderDirection.topToBottom
          ? Axis.vertical
          : Axis.horizontal,
      reverse: widget.readerDirection == ReaderDirection.rightToLeft,
      backgroundDecoration: const BoxDecoration(color: Colors.black),
      loadingBuilder: (context, event) => LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          return buildLoading(
              context, constraints.maxWidth, constraints.maxHeight);
        },
      ),
      pageController: _pageController,
      onPageChanged: _onGalleryPageChange,
      scaleStateChangedCallback: (state) => _wheelScale = state,
      itemCount: widget.chapter.images.length,
      allowImplicitScrolling: true,
      builder: (BuildContext context, int index) {
        final reloadKey = _reloadKeys[index] ?? 0;
        final imageProvider =
            PageImageProvider(widget.chapter.id, widget.chapter.images[index]);

        return PhotoViewGalleryPageOptions.customChild(
          disableGestures:
              currentReaderControllerType == ReaderControllerType.touchDouble ||
                  currentReaderControllerType ==
                      ReaderControllerType.touchDoubleOnceNext,
          child: readerMouseWheel(
            enabled: () => _wheelPageEnabled,
            onScroll: _wheel.onScroll,
            child: LayoutBuilder(
            key: ValueKey(
                'page_${widget.chapter.id}_${widget.chapter.images[index]}_$reloadKey'),
            builder: (BuildContext context, BoxConstraints constraints) {
              return Padding(
                padding: readerSidePaddingOf(
                  context,
                  constraints,
                  verticalReader: widget.readerDirection ==
                      ReaderDirection.topToBottom,
                ),
                child: Image(
                key: ValueKey(
                    'image_${widget.chapter.id}_${widget.chapter.images[index]}_$reloadKey'),
                image: imageProvider,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) {
                    return child;
                  }
                  return buildLoading(
                    context,
                    constraints.maxWidth,
                    constraints.maxHeight,
                  );
                },
                errorBuilder: (b, e, s) {
                  debugPrient("$e,$s");
                  return buildError(
                    context,
                    constraints.maxWidth,
                    constraints.maxHeight,
                    onReload: () => _reloadImage(index),
                    error: e,
                    onRetry: () => _reloadImage(index, download: false),
                  );
                },
              ),
              );
            },
          ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _wheel.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget _buildViewer() {
    return Column(
      children: [
        Container(height: _fullScreen ? 0 : super._appBarHeight()),
        Expanded(
          child: Stack(
            children: [
              _buildGallery(),
              _buildNextEpController(),
            ],
          ),
        ),
        Container(height: _fullScreen ? 0 : super._bottomBarHeight()),
      ],
    );
  }

  @override
  _needJumpTo(int pageIndex, bool animation) {
    if (animation) {
      _pageController.animateToPage(
        pageIndex,
        duration: const Duration(milliseconds: 400),
        curve: Curves.ease,
      );
    } else {
      _pageController.jumpToPage(pageIndex);
    }
    _preloadJump(pageIndex);
  }

  void _onGalleryPageChange(int to) {
    var toIndex = to * 2;
    // 提前加载
    for (var i = toIndex + 1;
        i < toIndex + 3 && i < widget.chapter.images.length;
        i++) {
      final ip = PageImageProvider(widget.chapter.id, widget.chapter.images[i]);
      precacheImage(ip, context);
    }
    // 提前加载
    super._onCurrentChange(to);
  }

  _preloadJump(int index, {bool init = false}) {
    fn() {
      for (var i = index - 1; i < index + 3; i++) {
        if (i < 0 || i >= widget.chapter.images.length) continue;
        final ip =
            PageImageProvider(widget.chapter.id, widget.chapter.images[i]);
        precacheImage(ip, context);
      }
    }

    if (init) {
      WidgetsBinding.instance.addPostFrameCallback((_) => fn());
    } else {
      fn();
    }
  }

  Widget _buildNextEpController() {
    if (super._fullscreenController()) {
      return Container();
    }
    if (_current < widget.chapter.images.length - 1) return Container();
    return Align(
      alignment: Alignment.bottomRight,
      child: Material(
        color: Colors.transparent,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding:
              const EdgeInsets.only(left: 10, right: 10, top: 4, bottom: 4),
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(10),
              bottomLeft: Radius.circular(10),
            ),
            color: Color(0x88000000),
          ),
          child: GestureDetector(
            onTap: () {
              if (super._hasNextEp()) {
                super._onNextAction();
              } else {
                Navigator.of(context).pop();
              }
            },
            child: Text(super._hasNextEp() ? '下一章' : '结束阅读',
                style: const TextStyle(color: Colors.white)),
          ),
        ),
      ),
    );
  }
}

class _ListViewReaderState extends _ComicReaderState {
  var _controllerTime = DateTime.now().millisecondsSinceEpoch + 400;
  final List<Size?> _trueSizes = [];
  late final zoomable.ItemScrollController _itemScrollController;
  late final zoomable.ItemPositionsListener _itemPositionsListener;
  late final zoomable.ScrollOffsetController _scrollOffsetController;
  late final ReaderWheel _wheel;

  @override
  void initState() {
    for (final _ in widget.chapter.images) {
      _trueSizes.add(null);
    }
    _itemScrollController = zoomable.ItemScrollController();
    _scrollOffsetController = zoomable.ScrollOffsetController();
    _itemPositionsListener = zoomable.ItemPositionsListener.create();
    _itemPositionsListener.itemPositions.addListener(_onListCurrentChange);
    _wheel = _newListWheel(
      itemScrollController: _itemScrollController,
      scrollOffsetController: _scrollOffsetController,
      lastIndex: widget.chapter.images.length - 1,
    );
    super.initState();
  }

  @override
  void dispose() {
    _wheel.dispose();
    _itemPositionsListener.itemPositions.removeListener(_onListCurrentChange);
    super.dispose();
  }

  @override
  void _needJumpTo(int index, bool animation) {
    if (!animation || currentNoAnimation()) {
      _itemScrollController.jumpTo(index: index);
      return;
    }
    if (DateTime.now().millisecondsSinceEpoch < _controllerTime) {
      return;
    }
    _controllerTime = DateTime.now().millisecondsSinceEpoch + 400;
    _itemScrollController.scrollTo(
      index: index,
      duration: const Duration(milliseconds: 400),
    );
  }

  void _onListCurrentChange() {
    final to =
        _findFirstVisibleIndex(_itemPositionsListener.itemPositions.value);
    if (to != null && to >= 0 && to < widget.chapter.images.length) {
      super._onCurrentChange(to);
    }
  }

  int? _findFirstVisibleIndex(Iterable<zoomable.ItemPosition> positions) {
    final visible = positions
        .where((p) => p.itemTrailingEdge > 0 && p.itemLeadingEdge < 1)
        .toList();
    if (visible.isEmpty) return null;
    visible.sort((a, b) => a.index.compareTo(b.index));
    return visible.first.index;
  }

  @override
  Widget _buildViewer() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.black,
      ),
      child: _buildList(),
    );
  }

  Widget _buildList() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // reload _images size
        List<Widget> _images = [];
        for (var index = 0; index < widget.chapter.images.length; index++) {
          late Size renderSize;
          if (_trueSizes[index] != null) {
            if (widget.readerDirection == ReaderDirection.topToBottom) {
              final contentWidth = readerSideFrame(
                verticalReader: true,
                viewport: Size(constraints.maxWidth, constraints.maxHeight),
              ).fit(constraints.maxWidth);
              renderSize = Size(
                contentWidth,
                contentWidth *
                    _trueSizes[index]!.height /
                    _trueSizes[index]!.width,
              );
            } else {
              final maxHeight = _webToonHorizontalHeight(constraints);
              renderSize = Size(
                maxHeight *
                    _trueSizes[index]!.width /
                    _trueSizes[index]!.height,
                maxHeight,
              );
            }
          } else {
            if (widget.readerDirection == ReaderDirection.topToBottom) {
              final contentWidth = readerSideFrame(
                verticalReader: true,
                viewport: Size(constraints.maxWidth, constraints.maxHeight),
              ).fit(constraints.maxWidth);
              renderSize = Size(contentWidth, contentWidth / 2);
            } else {
              // ReaderDirection.LEFT_TO_RIGHT
              // ReaderDirection.RIGHT_TO_LEFT
              renderSize = Size(
                constraints.maxWidth / 2,
                _webToonHorizontalHeight(constraints),
              );
            }
          }
          var currentIndex = index;
          onTrueSize(Size size) {
            if (_trueSizes[currentIndex] == size) return;
            setState(() {
              _trueSizes[currentIndex] = size;
            });
          }

          final imageName = widget.chapter.images[index];
          _images.add(
            JMPageImage(
              widget.chapter.id,
              imageName,
              key: ValueKey('${widget.chapter.id}\n$imageName'),
              width: renderSize.width,
              height: renderSize.height,
              onTrueSize: onTrueSize,
            ),
          );
        }
        return zoomable.ZoomablePositionedList.separated(
          onPointerScroll: _wheel.onScroll,
          scrollOffsetController: _scrollOffsetController,
          gestureSpeed: currentGestureSpeed(),
          dragRegionLock: currentDragRegionLock(),
          minScale: readerZoomMinScale,
          maxScale: readerZoomMaxScale,
          doubleTapScale: readerZoomDoubleTapScale,
          doubleTapAnimationDuration: currentNoAnimation()
              ? Duration.zero
              : const Duration(milliseconds: 200),
          enableDoubleTapZoom:
              currentReaderControllerType != ReaderControllerType.touchDouble &&
                  currentReaderControllerType !=
                      ReaderControllerType.touchDoubleOnceNext,
          initialScrollIndex: widget.startIndex,
          scrollDirection: widget.readerDirection == ReaderDirection.topToBottom
              ? Axis.vertical
              : Axis.horizontal,
          reverse: widget.readerDirection == ReaderDirection.rightToLeft,
          padding: _webToonPadding(
              widget.readerDirection == ReaderDirection.topToBottom),
          separatorBuilder: (context, index) => readerImageGapSeparator(
            index: index,
            imageCount: _images.length,
            gap: readerImageGapOf(constraints, verticalReader: widget.readerDirection == ReaderDirection.topToBottom),
            verticalReader: widget.readerDirection == ReaderDirection.topToBottom,
          ),
          itemScrollController: _itemScrollController,
          itemPositionsListener: _itemPositionsListener,
          itemCount: widget.chapter.images.length + 1,
          itemBuilder: (BuildContext context, int index) {
            if (widget.chapter.images.length == index) {
              return _buildNextEp();
            }
            return readerSideFrame(
              verticalReader:
                  widget.readerDirection == ReaderDirection.topToBottom,
              viewport: Size(constraints.maxWidth, constraints.maxHeight),
            ).place(_images[index]);
          },
        );
      },
    );
  }

  Widget _buildNextEp() {
    if (super._fullscreenController()) {
      return Container();
    }
    return Container(
      padding: const EdgeInsets.all(20),
      child: MaterialButton(
        onPressed: () {
          if (super._hasNextEp()) {
            super._onNextAction();
          } else {
            Navigator.of(context).pop();
          }
        },
        textColor: Colors.white,
        child: Container(
          padding: const EdgeInsets.only(top: 40, bottom: 40),
          child: Text(super._hasNextEp() ? '下一章' : '结束阅读'),
        ),
      ),
    );
  }
}

///////////////////////////////////////////////////////////////////////////////

class _TwoPageGalleryReaderState extends _ComicReaderState {
  late PageController _pageController;
  late final List<Size?> _trueSizes = [];
  List<ImageProvider> ips = [];
  List<PhotoViewGalleryPageOptions> options = [];
  late PhotoViewGallery _view;
  final Map<int, int> _imageProviderKeys = {};
  late final ReaderWheel _wheel;
  PhotoViewScaleState _wheelScale = PhotoViewScaleState.initial;

  bool get _wheelPageEnabled =>
      _wheelScale == PhotoViewScaleState.initial ||
      _wheelScale == PhotoViewScaleState.zoomedOut;

  @override
  void initState() {
    // 需要先初始化 super._startIndex 才能使用, 所以在上面
    for (final _ in widget.chapter.images) {
      _trueSizes.add(null);
    }
    super.initState();
    _pageController = PageController(initialPage: widget.startIndex ~/ 2);
    _wheel = _newPageWheel(_wheelTurn);
    for (var index = 0; index < widget.chapter.images.length; index++) {
      _imageProviderKeys[index] = 0;
      ips.add(PageImageProvider(
        widget.chapter.id,
        widget.chapter.images[index],
      ));
    }
    _buildOptions();
    _buildView();
    _preloadJump(widget.startIndex, init: true);
  }

  void _buildView() {
    _view = PhotoViewGallery(
      pageController: _pageController,
      pageOptions: options,
      scrollDirection: widget.readerDirection == ReaderDirection.topToBottom
          ? Axis.vertical
          : Axis.horizontal,
      reverse: widget.readerDirection == ReaderDirection.rightToLeft,
      onPageChanged: _onGalleryPageChange,
      scaleStateChangedCallback: (state) => _wheelScale = state,
      backgroundDecoration: BoxDecoration(color: Colors.black),
    );
  }

  void _buildOptions() {
    options.clear();
    for (var index = 0; index < ips.length; index += 2) {
      // 两页
      late ImageProvider leftIp = ips[index];
      late ImageProvider rightIp = ips[index + 1];
      late int leftIndex = index;
      late int rightIndex = index + 1;
      if (index + 1 < ips.length) {
        leftIp = ips[index];
        rightIp = ips[index + 1];
        leftIndex = index;
        rightIndex = index + 1;
      } else {
        leftIp = ips[index];
        // ImageProvider by color black
        rightIp = const AssetImage('lib/assets/0.png');
        leftIndex = index;
        rightIndex = -1; // 表示右侧是占位图
      }
      if (currentTwoPageDirection == TwoPageDirection.rightToLeft) {
        final temp = leftIp;
        final tempIndex = leftIndex;
        leftIp = rightIp;
        leftIndex = rightIndex;
        rightIp = temp;
        rightIndex = tempIndex;
      }
      options.add(
        PhotoViewGalleryPageOptions.customChild(
          disableGestures:
              currentReaderControllerType == ReaderControllerType.touchDouble ||
                  currentReaderControllerType ==
                      ReaderControllerType.touchDoubleOnceNext,
          child: readerMouseWheel(
            enabled: () => _wheelPageEnabled,
            onScroll: _wheel.onScroll,
            child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              return Padding(
                padding: readerSidePaddingOf(
                  context,
                  constraints,
                  verticalReader: widget.readerDirection ==
                      ReaderDirection.topToBottom,
                ),
                child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Image(
                        key: leftIndex >= 0
                            ? ValueKey(_imageProviderKeys[leftIndex])
                            : null,
                        image: leftIp,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) {
                            return child;
                          }
                          return buildLoading(
                            context,
                            constraints.maxWidth / 2,
                            constraints.maxHeight / 2,
                          );
                        },
                        errorBuilder: (b, e, s) {
                          debugPrient("$e,$s");
                          return buildError(
                            context,
                            constraints.maxWidth / 2,
                            constraints.maxHeight / 2,
                            onReload: leftIndex >= 0
                                ? () => _reloadImage(leftIndex)
                                : null,
                            error: e,
                            onRetry: leftIndex >= 0
                                ? () => _reloadImage(leftIndex, download: false)
                                : null,
                          );
                        },
                      ),
                    ),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Image(
                        key: rightIndex >= 0
                            ? ValueKey(_imageProviderKeys[rightIndex])
                            : null,
                        image: rightIp,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) {
                            return child;
                          }
                          return buildLoading(
                            context,
                            constraints.maxWidth / 2,
                            constraints.maxHeight / 2,
                          );
                        },
                        errorBuilder: (b, e, s) {
                          debugPrient("$e,$s");
                          return buildError(
                            context,
                            constraints.maxWidth / 2,
                            constraints.maxHeight / 2,
                            onReload: rightIndex >= 0
                                ? () => _reloadImage(rightIndex)
                                : null,
                            error: e,
                            onRetry: rightIndex >= 0
                                ? () => _reloadImage(rightIndex, download: false)
                                : null,
                          );
                        },
                      ),
                    ),
                  ),
                ],
                ),
              );
            },
          ),
          ),
        ),
      );
    }
  }

  /// `download` 为 false 时保留原图，只重新处理。
  void _reloadImage(int index, {bool download = true}) async {
    if (mounted) {
      final oldProvider = ips[index];
      await oldProvider.evict();
      if (download) {
        await methods.deleteJmPageImageCache(
          widget.chapter.id,
          widget.chapter.images[index],
        );
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _imageProviderKeys[index] = (_imageProviderKeys[index] ?? 0) + 1;
        ips[index] =
            PageImageProvider(widget.chapter.id, widget.chapter.images[index]);
        _buildOptions();
        // 只重新构建 view，不改变整个组件的 key
        _buildView();
      });
    }
  }

  @override
  void dispose() {
    _wheel.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _wheelTurn(int direction) {
    if (!_pageController.hasClients) return Future.value();
    final current = _pageController.page?.round() ?? (_current ~/ 2);
    final last = (widget.chapter.images.length + 1) ~/ 2 - 1;
    if (last < 0) return Future.value();
    final index = (current + direction).clamp(0, last);
    if (index == current) return Future.value();
    if (readerWheelNoAnimation()) {
      _pageController.jumpToPage(index);
      return Future.value();
    }
    return _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 400),
      curve: Curves.ease,
    );
  }

  @override
  void _needJumpTo(int index, bool animation) {
    if (currentNoAnimation() || animation == false) {
      _pageController.jumpToPage(
        index ~/ 2,
      );
    } else {
      _pageController.animateToPage(
        index ~/ 2,
        duration: const Duration(milliseconds: 400),
        curve: Curves.ease,
      );
    }
    _preloadJump(index);
  }

  _preloadJump(int index, {bool init = false}) {
    fn() {
      for (var i = index - 2; i < index + 5; i++) {
        if (i < 0 || i >= ips.length) continue;
        final ip = ips[i];
        precacheImage(ip, context);
      }
    }

    if (init) {
      WidgetsBinding.instance.addPostFrameCallback((_) => fn());
    } else {
      fn();
    }
  }

  int? _pageOptionsStamp;

  @override
  Widget _buildViewer() {
    final stamp =
        Object.hash(currentReaderControllerType, currentTwoPageDirection);
    if (_pageOptionsStamp != stamp) {
      _pageOptionsStamp = stamp;
      _buildOptions();
    }
    _buildView();
    return Stack(
      children: [
        GestureDetector(
          child: _view,
        ),
        _buildNextEpController(),
      ],
    );
  }

  void _onGalleryPageChange(int to) {
    var toIndex = to * 2;
    // 提前加载
    for (var i = toIndex + 2; i < toIndex + 5 && i < ips.length; i++) {
      final ip = ips[i];
      precacheImage(ip, context);
    }
    // 包含一个下一章, 假设5张图片 0,1,2,3,4 length=5, 下一章=5
    if (to >= 0 && to < widget.chapter.images.length) {
      super._onCurrentChange(toIndex);
    }
  }

  Widget _buildNextEpController() {
    if (super._fullscreenController() ||
        _current < widget.chapter.images.length - 2) return Container();
    return Align(
      alignment: Alignment.bottomRight,
      child: Material(
        color: Colors.transparent,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding:
              const EdgeInsets.only(left: 10, right: 10, top: 4, bottom: 4),
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(10),
              bottomLeft: Radius.circular(10),
            ),
            color: Color(0x88000000),
          ),
          child: GestureDetector(
            onTap: () {
              if (_hasNextEp()) {
                _onNextAction();
              } else {
                Navigator.of(context).pop();
              }
            },
            child: Text(
              _hasNextEp() ? '下一章' : '结束阅读',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

///////////////////////////////////////////////////////////////////////////////
