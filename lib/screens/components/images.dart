import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_svg/svg.dart';
import 'package:jasmine/basic/commons.dart';
import 'package:jasmine/basic/log.dart';
import 'dart:io';
import 'dart:ui' as ui show Codec, instantiateImageCodec;

import 'package:jasmine/basic/methods.dart';
import 'package:jasmine/configs/image_upscale.dart';
import 'package:jasmine/configs/onnx_models.dart';
import 'package:jasmine/screens/components/types.dart';

import '../file_photo_view_screen.dart';
import 'reading_session.dart';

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

/// 一页怎么取，建立 `ReadingSession` 时使用。
PageLoader jmPageLoader(int id, String imageName) => PageLoader(
      name: '$id/$imageName',
      first: (reading) async {
        final page = await methods.jmPageSource(id, imageName, reading: reading);
        return (
          path: page.path,
          size: page.width == 0 ? null : Size(page.width.toDouble(), page.height.toDouble()),
          pending: page.pending,
          overlay: page.overlay,
        );
      },
      process: (reading) async {
        if (imageOnnxProcessOn) await guardColorizeQuota();
        return methods.jmPageProcess(id, imageName, reading: reading);
      },
      translate: (reading) => methods.translateJmPageImage(id, imageName, reading: reading),
      clear: () => methods.deleteJmPageImageCache(id, imageName),
      image: (path) => FileImage(File(path)),
    );

/// 图片处理设置变了，丢掉已经取到的路径和解码结果。
void resetPageImages() {
  resetReadingImages();
  PaintingBinding.instance.imageCache.clear();
}

/// 滚动阅读器里的一页，大小由阅读器给出。
class JMPageImage extends StatelessWidget {
  final PageState page;
  final double? width;
  final double? height;

  const JMPageImage(this.page, {super.key, this.width, this.height});

  @override
  Widget build(BuildContext context) => ReaderPageView(
        page: page,
        fit: BoxFit.cover,
        loading: (context) => buildLoading(context, width, height),
        error: (context, error) => buildError(
          context,
          width,
          height,
          error: error,
          onReload: page.reload,
          onRetry: page.retry,
        ),
        image: (context, path) => buildFile(context, path, width, height, gapless: true),
      );
}

/// 翻页阅读器里的一页，大小由外层决定。
class ReaderPageImage extends StatelessWidget {
  final PageState page;

  const ReaderPageImage(this.page, {super.key});

  Widget _failed(Object error) => LayoutBuilder(
        builder: (context, constraints) => buildError(
          context,
          constraints.maxWidth,
          constraints.maxHeight,
          error: error,
          onReload: page.reload,
          onRetry: page.retry,
        ),
      );

  @override
  Widget build(BuildContext context) => ReaderPageView(
        page: page,
        fit: BoxFit.contain,
        loading: (context) => LayoutBuilder(
          builder: (context, constraints) => buildLoading(context, constraints.maxWidth, constraints.maxHeight),
        ),
        error: (context, error) => _failed(error),
        image: (context, path) => Image(
          image: FileImage(File(path)),
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (context, error, stack) => _failed(error),
        ),
      );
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
    {BoxFit fit = BoxFit.cover, List<LongPressMenuItem>? longPressMenuItems, bool gapless = false}) {
  var image = Image(
    image: FileImage(File(file)),
    width: width,
    height: height,
    gaplessPlayback: gapless,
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
