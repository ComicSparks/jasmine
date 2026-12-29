import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_svg/svg.dart';
import 'package:jasmine/basic/commons.dart';
import 'package:jasmine/basic/log.dart';
import 'dart:io';
import 'dart:ui' as ui show Codec, instantiateImageCodec;

import 'package:jasmine/basic/methods.dart';
import 'package:jasmine/screens/components/types.dart';

import '../file_photo_view_screen.dart';
import 'translate_overlay.dart';

//JM3x4Cover
class JM3x4ImageProvider extends ImageProvider<JM3x4ImageProvider> {
  final int comicId;
  final double scale;

  JM3x4ImageProvider(this.comicId, {this.scale = 1.0});

  @override
  ImageStreamCompleter loadImage(JM3x4ImageProvider key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key),
      scale: key.scale,
    );
  }

  @override
  Future<JM3x4ImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<JM3x4ImageProvider>(this);
  }

  Future<ui.Codec> _loadAsync(JM3x4ImageProvider key) async {
    assert(key == this);
    return ui.instantiateImageCodec(
      await File(await methods.jm3x4Cover(comicId)).readAsBytes(),
    );
  }

  @override
  bool operator ==(dynamic other) {
    if (other.runtimeType != runtimeType) return false;
    final JM3x4ImageProvider typedOther = other;
    return comicId == typedOther.comicId && scale == typedOther.scale;
  }

  @override
  int get hashCode => Object.hash(comicId, scale);

  @override
  String toString() => '$runtimeType('
      ' comicId: ${describeIdentity(comicId)},'
      ' scale: $scale'
      ')';
}

// 远端图片
class JM3x4Cover extends StatefulWidget {
  final int comicId;
  final double? width;
  final double? height;
  final BoxFit fit;
  final List<LongPressMenuItem>? longPressMenuItems;

  const JM3x4Cover({
    Key? key,
    required this.comicId,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.longPressMenuItems,
  }) : super(key: key);

  @override
  State<StatefulWidget> createState() => _JM3x4CoverState();
}

class _JM3x4CoverState extends State<JM3x4Cover> {
  late Future<String> _future;

  @override
  void initState() {
    _future = methods.jm3x4Cover(widget.comicId);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return pathFutureImage(
      context,
      _future,
      widget.width,
      widget.height,
      fit: widget.fit,
      longPressMenuItems: widget.longPressMenuItems,
    );
  }
}

// 远端图片
class JMSquareCover extends StatefulWidget {
  final int comicId;
  final double? width;
  final double? height;
  final BoxFit fit;
  final List<LongPressMenuItem>? longPressMenuItems;

  const JMSquareCover({
    Key? key,
    required this.comicId,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.longPressMenuItems,
  }) : super(key: key);

  @override
  State<StatefulWidget> createState() => _JMSquareCoverState();
}

class _JMSquareCoverState extends State<JMSquareCover> {
  late Future<String> _future;

  @override
  void initState() {
    _future = methods.jmSquareCover(widget.comicId);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return pathFutureImage(
      context,
      _future,
      widget.width,
      widget.height,
      fit: widget.fit,
      longPressMenuItems: widget.longPressMenuItems,
    );
  }
}

class JMPhotoImage extends StatefulWidget {
  final String photoName;

  final double? width;
  final double? height;
  final BoxFit fit;

  const JMPhotoImage({
    Key? key,
    required this.photoName,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  }) : super(key: key);

  @override
  State<StatefulWidget> createState() => _JMPhotoImageState();
}

class _JMPhotoImageState extends State<JMPhotoImage> {
  late Future<String> _future;

  @override
  void initState() {
    _future = methods.jmPhotoImage(widget.photoName);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return pathFutureImage(
      context,
      _future,
      widget.width,
      widget.height,
      fit: widget.fit,
    );
  }
}

/// 一页的编号，建立 `ReadingSession` 时也用它。
String pageImageKey(int id, String imageName) => '$id\n$imageName';

typedef _Source = ({String path, Size size});

/// 取过的图。处理设置变化时要重新取。
final Map<String, Future<_Source>> _pageImageFetches = {};
final Map<String, _Source> _pageImageSources = {};

/// 图片处理设置变了，丢掉已经取到的路径和解码结果。
void resetPageImages() {
  _pageImageFetches.clear();
  _pageImageSources.clear();
  PaintingBinding.instance.imageCache.clear();
}

Future<_Source> _fetchPageImage(int id, String imageName, String reading) {
  final key = pageImageKey(id, imageName);
  final running = _pageImageFetches[key];
  if (running != null) return running;
  late final Future<_Source> fetch;
  fetch = () async {
    // 让出一次，下面的判断才能看到自己。
    await null;
    try {
      final path = await methods.jmPageImage(id, imageName, reading: reading);
      final size = await methods.imageSize(path);
      final source = (path: path, size: Size(size.w.toDouble(), size.h.toDouble()));
      if (identical(_pageImageFetches[key], fetch)) _pageImageSources[key] = source;
      return source;
    } finally {
      // 成功的在 _pageImageSources 里。失败和取消的不留，下次重新取。
      if (identical(_pageImageFetches[key], fetch)) _pageImageFetches.remove(key);
    }
  }();
  _pageImageFetches[key] = fetch;
  return fetch;
}

/// 提前取一页，翻到时直接显示。失败时等翻到那一页再提示。
Future<void> preloadPageImage(BuildContext context, int id, String imageName, ReadingSession session) async {
  try {
    final _Source source = _pageImageSources[pageImageKey(id, imageName)] ??
        await fetchForReading<_Source>(session, () => _fetchPageImage(id, imageName, session.id));
    if (context.mounted) await precacheImage(FileImage(File(source.path)), context);
  } catch (err) {
    if (!isReadingEnded(err)) debugPrient('preload $imageName: $err');
  }
}

/// 一页的加载过程：下载，需要时接着超分或加工，全部完成后才显示。
class PageImageLoader extends ChangeNotifier {
  final int id;
  final String imageName;
  final ReadingSession? session;

  _Source? _source;
  Object? _error;
  bool _closed = false;

  PageImageLoader(this.id, this.imageName, this.session) {
    _source = _pageImageSources[pageImageKey(id, imageName)];
    if (_source == null) _start();
  }

  String? get path => _source?.path;
  Object? get error => _error;

  /// 原图尺寸，超分后也按它排版。
  Size? get size => _source?.size;

  /// 只重新处理，下载过的原图保留。
  void retry() {
    _error = null;
    _start();
    notifyListeners();
  }

  /// 连原图一起重新下载。
  Future<void> reload() async {
    final key = pageImageKey(id, imageName);
    _pageImageFetches.remove(key);
    _pageImageSources.remove(key);
    _source = null;
    _error = null;
    notifyListeners();
    await methods.deleteJmPageImageCache(id, imageName);
    if (!_closed) await _start();
  }

  Future<void> _start() async {
    try {
      _source = await fetchForReading(session, () => _fetchPageImage(id, imageName, session?.id ?? ''));
    } catch (err) {
      // 阅读已经结束，不算错误，也不会再显示。
      if (isReadingEnded(err)) return;
      debugPrient('image $imageName: $err');
      _error = err;
    }
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}

/// 阅读页的图片，上面叠加译文。
Widget _translated(int id, String imageName, BoxFit fit, Widget child) => TranslateLayer(
      page: pageImageKey(id, imageName),
      fit: fit,
      load: (reading) => methods.translateJmPageImage(id, imageName, reading: reading),
      child: child,
    );

/// 滚动阅读器里的一页，大小由阅读器给出。
class JMPageImage extends StatefulWidget {
  final int id;
  final String imageName;
  final double? width;
  final double? height;
  final Function(Size size)? onTrueSize;

  const JMPageImage(this.id, this.imageName,
      {Key? key, this.width, this.height, this.onTrueSize})
      : super(key: key);

  @override
  State<StatefulWidget> createState() => _JMPageImageState();
}

class _JMPageImageState extends State<JMPageImage>
    with AutomaticKeepAliveClientMixin {
  PageImageLoader? _loader;
  ReadingSession? _session;
  Size? _reported;

  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = ReadingScope.of(context);
    if (_loader != null && session == _session) return;
    _session = session;
    _bind();
  }

  @override
  void didUpdateWidget(covariant JMPageImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id || oldWidget.imageName != widget.imageName) {
      _bind();
    }
  }

  @override
  void dispose() {
    _loader?.dispose();
    super.dispose();
  }

  void _bind() {
    _reported = null;
    _loader?.dispose();
    final loader = _loader = PageImageLoader(widget.id, widget.imageName, _session)..addListener(_changed);
    if (loader.size != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reportSize();
      });
    }
  }

  void _changed() {
    if (!mounted) return;
    _reportSize();
    setState(() {});
  }

  void _reportSize() {
    final size = _loader?.size;
    if (size == null || size == _reported) return;
    _reported = size;
    widget.onTrueSize?.call(size);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final loader = _loader!;
    final path = loader.path;
    if (path == null) {
      if (loader.error == null) return buildLoading(context, widget.width, widget.height);
      return buildError(
        context,
        widget.width,
        widget.height,
        error: loader.error,
        onReload: loader.reload,
        onRetry: loader.retry,
      );
    }
    return _translated(
      widget.id,
      widget.imageName,
      BoxFit.cover,
      buildFile(context, path, widget.width, widget.height),
    );
  }
}

/// 翻页阅读器里的一页，大小由外层决定。
class ReaderPageImage extends StatefulWidget {
  final int id;
  final String imageName;

  const ReaderPageImage(this.id, this.imageName, {super.key});

  @override
  State<ReaderPageImage> createState() => _ReaderPageImageState();
}

class _ReaderPageImageState extends State<ReaderPageImage> {
  PageImageLoader? _loader;
  ReadingSession? _session;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = ReadingScope.of(context);
    if (_loader != null && session == _session) return;
    _session = session;
    _bind();
  }

  @override
  void didUpdateWidget(covariant ReaderPageImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id || oldWidget.imageName != widget.imageName) _bind();
  }

  @override
  void dispose() {
    _loader?.dispose();
    super.dispose();
  }

  void _bind() {
    _loader?.dispose();
    _loader = PageImageLoader(widget.id, widget.imageName, _session)
      ..addListener(() {
        if (mounted) setState(() {});
      });
  }

  Widget _failed(PageImageLoader loader, Object error) => LayoutBuilder(
        builder: (context, constraints) => buildError(
          context,
          constraints.maxWidth,
          constraints.maxHeight,
          error: error,
          onReload: loader.reload,
          onRetry: loader.retry,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final loader = _loader!;
    final path = loader.path;
    if (path == null) {
      final error = loader.error;
      if (error != null) return _failed(loader, error);
      return LayoutBuilder(
        builder: (context, constraints) => buildLoading(context, constraints.maxWidth, constraints.maxHeight),
      );
    }
    return _translated(
      widget.id,
      widget.imageName,
      BoxFit.contain,
      Image(
        image: FileImage(File(path)),
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (context, error, stack) => _failed(loader, error),
      ),
    );
  }
}

Widget pathFutureImage(
    BuildContext context, Future<String> future, double? width, double? height,
    {BoxFit fit = BoxFit.cover,
    List<LongPressMenuItem>? longPressMenuItems,
    Key? key,
    VoidCallback? onReload}) {
  // 使用 key 来确保 FutureBuilder 完全重建
  return FutureBuilder<String>(
      key: key,
      future: future,
      builder: (BuildContext context, AsyncSnapshot<String> snapshot) {
        // 检查是否有错误
        if (snapshot.hasError) {
          debugPrient("${snapshot.error}");
          debugPrient("${snapshot.stackTrace}");
          return buildError(
            context,
            width,
            height,
            longPressMenuItems: longPressMenuItems,
            onReload: onReload,
            error: snapshot.error,
            onRetry: onReload,
          );
        }
        // 检查是否完成
        if (snapshot.connectionState == ConnectionState.done) {
          return buildFile(
            context,
            snapshot.data!,
            width,
            height,
            fit: fit,
            longPressMenuItems: longPressMenuItems,
          );
        }
        // 其他状态（waiting, active, none）都显示加载状态
        return buildLoading(
          context,
          width,
          height,
          longPressMenuItems: longPressMenuItems,
        );
      });
}

// 通用方法

Widget buildSvg(String source, double? width, double? height,
    {Color? color, double? margin}) {
  var widget = Container(
    width: width,
    height: height,
    padding: margin != null ? EdgeInsets.all(10) : null,
    child: Center(
      child: SvgPicture.asset(
        source,
        width: width,
        height: height,
        color: color,
      ),
    ),
  );
  return GestureDetector(onLongPress: () {}, child: widget);
}

Widget buildMock(double? width, double? height) {
  var widget = Container(
    width: width,
    height: height,
    padding: EdgeInsets.all(10),
    child: Center(
      child: SvgPicture.asset(
        'lib/assets/unknown.svg',
        width: width,
        height: height,
        color: Colors.grey.shade600,
      ),
    ),
  );
  return GestureDetector(onLongPress: () {}, child: widget);
}

/// 去掉异常类型前缀，只留给用户看的内容。
String errorText(Object error) {
  var text = '$error'.trim();
  final wrapped = RegExp(r'^\w*(?:Exception|Error)\((.*)\)$', dotAll: true).firstMatch(text);
  if (wrapped != null) text = wrapped.group(1)!;
  text = text.replaceFirst(RegExp(r'^(?:\w*(?:Exception|Error)|Bad state): '), '');
  final trace = text.indexOf('\n\nStack backtrace');
  return (trace < 0 ? text : text.substring(0, trace)).trim();
}

/// 出错的位置显示具体原因和重试按钮。位置太小（封面）时只显示图标。
Widget buildError(BuildContext context, double? width, double? height,
    {List<LongPressMenuItem>? longPressMenuItems,
    VoidCallback? onReload,
    Object? error,
    VoidCallback? onRetry}) {
  final view = SizedBox(
    width: width,
    height: height,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final shortest = constraints.biggest.shortestSide;
        final roomy = shortest.isInfinite || shortest >= 160;
        final Widget child;
        if (error == null || !roomy) {
          child = Icon(
            Icons.error_outline,
            size: shortest.isInfinite ? null : shortest.clamp(0.0, 48.0),
            color: Colors.grey,
          );
        } else {
          child = Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 36, color: Colors.grey),
                const SizedBox(height: 10),
                Text(
                  errorText(error),
                  textAlign: TextAlign.center,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
                if (onRetry != null) ...[
                  const SizedBox(height: 4),
                  // 只有图标可点，其余位置仍归阅读器的点击翻页和菜单。
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onRetry,
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Icon(Icons.refresh, size: 28, color: Colors.grey),
                    ),
                  ),
                ],
              ],
            ),
          );
        }
        return Center(child: child);
      },
    ),
  );
  if (onReload != null ||
      (longPressMenuItems != null && longPressMenuItems.isNotEmpty)) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () async {
        List<String> menuItems = [];
        if (onReload != null) {
          menuItems.add('重新加载');
        }
        if (longPressMenuItems != null && longPressMenuItems.isNotEmpty) {
          menuItems.addAll(longPressMenuItems.map((e) => e.title));
        }
        if (menuItems.isEmpty) return;

        String? choose = await chooseListDialog(
          context,
          title: '请选择',
          values: menuItems,
        );
        if (choose == '重新加载' && onReload != null) {
          onReload();
        } else {
          for (var item in longPressMenuItems ?? []) {
            if (item.title == choose) {
              item.onChoose();
              break;
            }
          }
        }
      },
      child: view,
    );
  }
  return view;
}

Widget buildLoading(BuildContext context, double? width, double? height,
    {List<LongPressMenuItem>? longPressMenuItems}) {
  double? size;
  if (width != null && height != null) {
    size = width < height ? width : height;
  }
  var loading = SizedBox(
    width: width,
    height: height,
    child: Center(
      child: Icon(
        Icons.downloading,
        size: size,
        color: Colors.grey.withAlpha(150),
      ),
    ),
  );
  if (longPressMenuItems != null && longPressMenuItems.isNotEmpty) {
    return GestureDetector(
      onLongPress: () async {
        String? choose = await chooseListDialog(
          context,
          title: '请选择',
          values: longPressMenuItems.map((e) => e.title).toList(),
        );
        for (var item in longPressMenuItems) {
          if (item.title == choose) {
            item.onChoose();
            break;
          }
        }
      },
      child: loading,
    );
  }
  return loading;
}

Widget buildFile(
    BuildContext context, String file, double? width, double? height,
    {BoxFit fit = BoxFit.cover, List<LongPressMenuItem>? longPressMenuItems}) {
  var image = Image(
    image: FileImage(File(file)),
    width: width,
    height: height,
    errorBuilder: (a, b, c) {
      debugPrient("$b");
      debugPrient("$c");
      return buildError(context, width, height, error: b);
    },
    fit: fit,
  );
  return GestureDetector(
    onLongPress: () async {
      String? choose = await chooseListDialog(
        context,
        title: '请选择',
        values: [
          '预览图片',
          ...Platform.isAndroid || Platform.isIOS
              ? [
                  '保存图片到相册',
                ]
              : [],
          ...!Platform.isIOS
              ? [
                  '保存图片到文件',
                ]
              : [],
          ...longPressMenuItems?.map((e) => e.title) ?? [],
        ],
      );
      switch (choose) {
        case '预览图片':
          Navigator.of(context).push(MaterialPageRoute(
            builder: (context) => FilePhotoViewScreen(file),
          ));
          break;
        case '保存图片到相册':
          saveImageFileToGallery(context, file);
          break;
        case '保存图片到文件':
          saveImageFileToFile(context, file);
          break;
        default:
          for (var item in longPressMenuItems ?? []) {
            if (item.title == choose) {
              item.onChoose();
              break;
            }
          }
          break;
      }
    },
    child: image,
  );
}
