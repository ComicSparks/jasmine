import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:jasmine/src/rust/api/upscale.dart' as rust_upscale;

import '../basic/methods.dart';
import '../screens/onnx_models_screen.dart';
import 'onnx_models.dart';

/// 图片处理方式，三者互斥。
enum ImageProcessEngine { none, upscale, onnx }

enum ImageUpscaleMode { off, screenWidth, screenHeight, always }

enum ImageUpscaleType { artcnn, acnet, anime4k, lanczos3, fsr1 }

ImageProcessEngine _engine = ImageProcessEngine.none;
ImageUpscaleMode _mode = ImageUpscaleMode.off;
int _threshold = 50;
ImageUpscaleType _type = ImageUpscaleType.anime4k;
String _param = 's';
int _factor = 2;
int _threads = 1;
String _device = '';
int _gpuVendor = 0;
int _gpuDeviceId = 0;
String _gpuName = '';
String _gpuBackend = '';
List<_Gpu> _gpus = [];
int _notedW = 0;
int _notedH = 0;

class _Gpu {
  final String name;
  final String backend;
  final int vendor;
  final int device;
  const _Gpu(this.name, this.backend, this.vendor, this.device);

  bool get matches =>
      vendor == _gpuVendor &&
      device == _gpuDeviceId &&
      name == _gpuName &&
      backend == _gpuBackend;
}

Future<String> _load(String key, String fallback) async {
  final value = await methods.loadProperty(key);
  return value.isEmpty ? fallback : value;
}

const _zh = {
  'process': '图片处理',
  'engine_none': '无',
  'engine_upscale': '超分',
  'engine_hint': '超分和 ONNX 只能选一种。处理失败时会显示错误',
  'mode': '处理条件',
  'off': '关闭',
  'screen_width': '屏幕宽度',
  'screen_height': '屏幕高度',
  'always': '始终',
  'mode_hint': '屏幕宽度按窄边比较，屏幕高度按宽边比较，单位是物理像素',
  'threshold': '超分临界值',
  'below': '小于 {n}%',
  'threshold_hint': '图片这一边小于屏幕参考边的这个百分比时才处理',
  'type': '超分类型',
  'param': '类型参数',
  'factor': '超分倍数',
  'factor_hint': '3 倍和 5 倍时，卷积网络会多做一轮 2 倍',
  'scale': '缩放尺寸',
  'screen_scale_hint': '宽度缩放到当前屏幕的物理宽度，高度按原图比例',
  'threads': '超分线程数',
  'threads_hint': '同时进行的超分数量，默认 1。提高线程数不一定会提高性能',
  'device': '缩放设备',
  'cpu': 'CPU',
  'slow_c4f32': '很慢，大约是 C4F16 的四倍计算量',
  'slow_acnet': '偏慢',
  'slow_m': '比 S 慢',
  'fsr_hint': '不是倍数。0 最锐，默认 0.2，数值越小越锐',
  'gpu': 'GPU: {name}',
  'gpu_hint': '可能会让界面卡顿',
};

String _t(String key) => _zh[key] ?? key;

Future<void> initImageUpscale() async {
  final modeName = await _load('imageUpscaleMode', 'off');
  _mode = ImageUpscaleMode.values.firstWhere(
    (item) => item.name == modeName,
    orElse: () => ImageUpscaleMode.off,
  );
  final engineName = await _load('imageProcessEngine', '');
  // 旧版本没有这一项，按超分条件推出。
  _engine = ImageProcessEngine.values.firstWhere(
    (item) => item.name == engineName,
    orElse: () => _mode == ImageUpscaleMode.off ? ImageProcessEngine.none : ImageProcessEngine.upscale,
  );
  await initOnnx();
  _threshold = (int.tryParse(await _load('imageUpscaleThreshold', '50')) ?? 50)
      .clamp(1, 100);
  final typeName = await _load('imageUpscaleType', 'anime4k');
  _type = ImageUpscaleType.values.firstWhere(
    (item) => item.name == typeName,
    orElse: () => ImageUpscaleType.anime4k,
  );
  _param = await _load('imageUpscaleParam', 's');
  _factor = int.tryParse(await _load('imageUpscaleFactor', '2')) ?? 2;
  _threads = (int.tryParse(await _load('imageUpscaleThreads', '1')) ?? 1).clamp(1, 10);
  _device = await _load('imageUpscaleDevice', '');
  _gpuVendor = int.tryParse(await _load('imageUpscaleGpuVendor', '0')) ?? 0;
  _gpuDeviceId = int.tryParse(await _load('imageUpscaleGpuDevice', '0')) ?? 0;
  _gpuName = await _load('imageUpscaleGpuName', '');
  _gpuBackend = await _load('imageUpscaleGpuBackend', '');
  _normalizeParam();
  final storedFactor = _factor;
  _normalizeFactor();
  if (_factor != storedFactor) await _save('imageUpscaleFactor', '$_factor');
  if (_type.name != typeName) await _setType(ImageUpscaleType.anime4k);
  try {
    final listed = await listUpscaleGpus();
    _gpus = listed
        .map((gpu) => _Gpu(gpu.name, gpu.backend, gpu.vendor, gpu.device))
        .toList();
  } catch (_) {
    _gpus = [];
  }
  if (_device != 'cpu' && _device != 'gpu') {
    await _setCpu();
  } else if (_device == 'gpu' && !_gpus.any((gpu) => gpu.matches)) {
    await _setCpu();
  }
}

/// 把当前屏幕物理尺寸交给 Rust。取图时用它判断要不要超分，以及缩放到屏幕宽。
void noteUpscaleView(BuildContext context) {
  final size = View.of(context).physicalSize;
  final w = size.width.round();
  final h = size.height.round();
  if (w <= 0 || h <= 0 || (w == _notedW && h == _notedH)) return;
  _notedW = w;
  _notedH = h;
  try {
    rust_upscale.noteUpscaleView(width: w, height: h);
  } catch (err) {
    debugPrint('upscale view: $err');
  }
}

Future<void> _save(String key, String value) async {
  await methods.saveProperty(key, value);
  imageProcessChanged();
}

Future<void> _setType(ImageUpscaleType type) async {
  _type = type;
  _param = _defaultParam(type);
  _normalizeFactor();
  await _save('imageUpscaleType', type.name);
  await _save('imageUpscaleParam', _param);
  await _save('imageUpscaleFactor', '$_factor');
}

Future<void> _setCpu() async {
  _device = 'cpu';
  _gpuVendor = 0;
  _gpuDeviceId = 0;
  _gpuName = '';
  _gpuBackend = '';
  await _save('imageUpscaleDevice', 'cpu');
  await _save('imageUpscaleGpuVendor', '0');
  await _save('imageUpscaleGpuDevice', '0');
  await _save('imageUpscaleGpuName', '');
  await _save('imageUpscaleGpuBackend', '');
}

Future<void> _setGpu(_Gpu gpu) async {
  _device = 'gpu';
  _gpuVendor = gpu.vendor;
  _gpuDeviceId = gpu.device;
  _gpuName = gpu.name;
  _gpuBackend = gpu.backend;
  await _save('imageUpscaleDevice', 'gpu');
  await _save('imageUpscaleGpuVendor', '${gpu.vendor}');
  await _save('imageUpscaleGpuDevice', '${gpu.device}');
  await _save('imageUpscaleGpuName', gpu.name);
  await _save('imageUpscaleGpuBackend', gpu.backend);
}

void _normalizeParam() {
  switch (_type) {
    case ImageUpscaleType.artcnn:
      if (_param != 'c4f32') _param = 'c4f16';
    case ImageUpscaleType.anime4k:
      if (_param != 'm' && _param != 'restore_s') _param = 's';
    case ImageUpscaleType.fsr1:
      final stops = double.tryParse(_param);
      if (stops == null) _param = '0.2';
    case ImageUpscaleType.acnet:
    case ImageUpscaleType.lanczos3:
      _param = '';
  }
}

String _defaultParam(ImageUpscaleType type) {
  switch (type) {
    case ImageUpscaleType.artcnn:
      return 'c4f16';
    case ImageUpscaleType.anime4k:
      return 's';
    case ImageUpscaleType.fsr1:
      return '0.2';
    case ImageUpscaleType.acnet:
    case ImageUpscaleType.lanczos3:
      return '';
  }
}

String _modeLabel(ImageUpscaleMode mode) {
  switch (mode) {
    case ImageUpscaleMode.off:
      return _t('off');
    case ImageUpscaleMode.screenWidth:
      return _t('screen_width');
    case ImageUpscaleMode.screenHeight:
      return _t('screen_height');
    case ImageUpscaleMode.always:
      return _t('always');
  }
}

String _typeLabel(ImageUpscaleType type) {
  switch (type) {
    case ImageUpscaleType.artcnn:
      return 'ArtCNN';
    case ImageUpscaleType.acnet:
      return 'ACNet';
    case ImageUpscaleType.anime4k:
      return 'Anime4K';
    case ImageUpscaleType.lanczos3:
      return 'Lanczos-3';
    case ImageUpscaleType.fsr1:
      return 'FSR1';
  }
}

String? _typeDetail(ImageUpscaleType type) {
  switch (type) {
    case ImageUpscaleType.acnet:
      return _t('slow_acnet');
    default:
      return null;
  }
}

String _paramLabel() {
  switch (_type) {
    case ImageUpscaleType.artcnn:
      return _param == 'c4f32' ? 'C4F32' : 'C4F16';
    case ImageUpscaleType.anime4k:
      if (_param == 'm') return 'M';
      if (_param == 'restore_s') return 'Restore+S';
      return 'S';
    case ImageUpscaleType.fsr1:
      return 'stops $_param';
    default:
      return '';
  }
}

String? _paramDetail() {
  if (_type == ImageUpscaleType.artcnn && _param == 'c4f32') return _t('slow_c4f32');
  if (_type == ImageUpscaleType.anime4k && _param == 'm') return _t('slow_m');
  if (_type == ImageUpscaleType.fsr1) return _t('fsr_hint');
  return null;
}

bool get _hasParam {
  switch (_type) {
    case ImageUpscaleType.artcnn:
    case ImageUpscaleType.anime4k:
    case ImageUpscaleType.fsr1:
      return true;
    case ImageUpscaleType.acnet:
    case ImageUpscaleType.lanczos3:
      return false;
  }
}

bool get _scaleToScreen => _type == ImageUpscaleType.lanczos3 || _type == ImageUpscaleType.fsr1;

void _normalizeFactor() {
  if (_factor == 0 && _scaleToScreen) return;
  if (_factor < 2 || _factor > 5) _factor = 2;
}

String _factorValue() => _factor == 0 ? _t('screen_width') : '$_factor×';

String? _factorDetail() {
  if (_factor == 0) return _t('screen_scale_hint');
  if (_factor != 3 && _factor != 5) return null;
  switch (_type) {
    case ImageUpscaleType.artcnn:
    case ImageUpscaleType.acnet:
    case ImageUpscaleType.anime4k:
      return _t('factor_hint');
    case ImageUpscaleType.lanczos3:
    case ImageUpscaleType.fsr1:
      return null;
  }
}

String _deviceLabel() {
  if (_device == 'gpu' && _gpuName.isNotEmpty) {
    return _t('gpu').replaceAll('{name}', _gpuName);
  }
  return _t('cpu');
}

class _Action {
  final IconData icon;
  final String title;
  final String value;
  final String? detail;
  final Future<void> Function(BuildContext context) run;
  const _Action(this.icon, this.title, this.value, this.detail, this.run);
}

/// 不支持 ONNX 的系统上，保存过的 ONNX 按“无”处理。
ImageProcessEngine get _activeEngine =>
    _engine == ImageProcessEngine.onnx && !onnxSupported ? ImageProcessEngine.none : _engine;

String _engineLabel(ImageProcessEngine engine) {
  switch (engine) {
    case ImageProcessEngine.none:
      return _t('engine_none');
    case ImageProcessEngine.upscale:
      return _t('engine_upscale');
    case ImageProcessEngine.onnx:
      return 'ONNX';
  }
}

List<_Action> _onnxActions() {
  final model = onnxModel;
  return [
    _Action(Icons.auto_awesome, onnxText('model'), model?.name ?? onnxText('none'), null, _openOnnxModels),
    if (model != null) ...[
      _Action(Icons.tune, onnxText('params'), _onnxParamsLabel(model), onnxText('params_hint'), _openOnnxParams),
      if (onnxGpu.isNotEmpty)
        _Action(
          Icons.memory,
          onnxText('device'),
          onnxDevice == 'gpu' ? 'GPU ($onnxGpu)' : 'CPU',
          onnxDevice == 'gpu' ? onnxText('gpu_hint') : null,
          _chooseOnnxDevice,
        ),
      _Action(
        Icons.photo_size_select_large,
        onnxText('condition'),
        _modeLabel(_onnxModeValue),
        _onnxModeValue == ImageUpscaleMode.always ? null : _t('mode_hint'),
        _chooseOnnxMode,
      ),
      if (_onnxModeValue != ImageUpscaleMode.always)
        _Action(
          Icons.straighten,
          onnxText('threshold'),
          onnxText('below', {'n': '$onnxThreshold'}),
          _t('threshold_hint'),
          _chooseOnnxThreshold,
        ),
    ],
  ];
}

String _onnxParamsLabel(OnnxModel model) => model.isUpscale
    ? '${onnxText('factor')} ${(model.params['factor'] as num).toStringAsFixed(1)}×'
    : '${onnxText('size')} ${model.params['size']}';

ImageUpscaleMode get _onnxModeValue => ImageUpscaleMode.values.firstWhere(
      (mode) => mode.name == onnxMode && mode != ImageUpscaleMode.off,
      orElse: () => ImageUpscaleMode.always,
    );

Future<void> _openOnnxModels(BuildContext context) async {
  await Navigator.of(context).push(MaterialPageRoute(builder: (context) => const OnnxModelsScreen()));
}

Future<void> _openOnnxParams(BuildContext context) async {
  final model = onnxModel;
  if (model == null) return;
  await Navigator.of(context).push(MaterialPageRoute(builder: (context) => OnnxParamsScreen(model: model)));
}

Future<void> _chooseOnnxDevice(BuildContext context) async {
  final picked = await _pick<String>(context, onnxText('device'), [
    ('cpu', 'CPU', null),
    ('gpu', 'GPU ($onnxGpu)', onnxText('gpu_hint')),
  ]);
  if (picked == null) return;
  onnxDevice = picked;
  await saveOnnxChoice();
}

Future<void> _chooseOnnxMode(BuildContext context) async {
  final picked = await _pickMode(context, onnxText('condition'));
  if (picked == null) return;
  onnxMode = picked.name;
  await saveOnnxChoice();
}

Future<void> _chooseOnnxThreshold(BuildContext context) async {
  final picked = await _pickThreshold(context, onnxThreshold);
  if (picked == null) return;
  onnxThreshold = picked.clamp(1, 100);
  await saveOnnxChoice();
}

Future<void> _chooseEngine(BuildContext context) async {
  final picked = await _pick<ImageProcessEngine>(context, _t('process'), [
    for (final engine in ImageProcessEngine.values)
      if (engine != ImageProcessEngine.onnx || onnxSupported) (engine, _engineLabel(engine), null),
  ]);
  if (picked == null) return;
  _engine = picked;
  if (picked == ImageProcessEngine.upscale && _mode == ImageUpscaleMode.off) {
    _mode = ImageUpscaleMode.screenWidth;
    await _save('imageUpscaleMode', _mode.name);
  }
  await _save('imageProcessEngine', picked.name);
  // 不用 ONNX 时把模型从内存里释放掉。
  if (picked != ImageProcessEngine.onnx) unawaited(onnxCall('release').catchError((_) => null));
}

List<_Action> _actions() {
  final engine = _activeEngine;
  final items = <_Action>[
    _Action(Icons.auto_fix_high, _t('process'), _engineLabel(engine), _t('engine_hint'), _chooseEngine),
  ];
  if (engine == ImageProcessEngine.onnx) items.addAll(_onnxActions());
  if (engine == ImageProcessEngine.upscale) {
    items.add(
      _Action(Icons.photo_size_select_large, _t('mode'), _modeLabel(_mode), _t('mode_hint'), _chooseMode),
    );
    if (_mode == ImageUpscaleMode.screenWidth || _mode == ImageUpscaleMode.screenHeight) {
      items.add(_Action(
        Icons.straighten,
        _t('threshold'),
        _t('below').replaceAll('{n}', '$_threshold'),
        _t('threshold_hint'),
        _chooseThreshold,
      ));
    }
    items.add(_Action(Icons.auto_awesome, _t('type'), _typeLabel(_type), _typeDetail(_type), _chooseType));
    if (_hasParam) {
      items.add(_Action(Icons.tune, _t('param'), _paramLabel(), _paramDetail(), _chooseParam));
    }
    items.add(_Action(
      Icons.zoom_in,
      _scaleToScreen ? _t('scale') : _t('factor'),
      _factorValue(),
      _factorDetail(),
      _chooseFactor,
    ));
    items.add(_Action(Icons.account_tree, _t('threads'), '$_threads', _t('threads_hint'), _chooseThreads));
    items.add(_Action(
      Icons.memory,
      _t('device'),
      _deviceLabel(),
      _device == 'gpu' ? _t('gpu_hint') : null,
      _chooseDevice,
    ));
  }
  return items;
}

List<Widget> imageUpscaleTiles(
  BuildContext context,
  void Function(void Function()) setState, {
  required bool reader,
}) {
  final color = reader ? Colors.white : null;
  final sub = reader ? Colors.white70 : null;
  return [
    Divider(color: reader ? Colors.white24 : null),
    for (final action in _actions())
      ListTile(
        leading: Icon(action.icon, color: color),
        title: Text(action.title, style: TextStyle(color: color)),
        subtitle: Text(
          action.detail == null ? action.value : '${action.value}\n${action.detail}',
          style: TextStyle(color: sub),
        ),
        onTap: () async {
          await action.run(context);
          setState(() {});
        },
      ),
  ];
}

Future<ImageUpscaleMode?> _pickMode(BuildContext context, String title) => _pick<ImageUpscaleMode>(
      context,
      title,
      [
        for (final mode in ImageUpscaleMode.values)
          if (mode != ImageUpscaleMode.off)
            (mode, _modeLabel(mode), mode == ImageUpscaleMode.always ? null : _t('mode_hint')),
      ],
    );

Future<void> _chooseMode(BuildContext context) async {
  final picked = await _pickMode(context, _t('mode'));
  if (picked == null) return;
  _mode = picked;
  await _save('imageUpscaleMode', picked.name);
}

Future<int?> _pickThreshold(BuildContext context, int current) {
  var value = current.toDouble();
  return showDialog<int>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: Text(_t('threshold')),
        content: StatefulBuilder(
          builder: (context, setLocal) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_t('below').replaceAll('{n}', '${value.round()}')),
                Slider(
                  min: 1,
                  max: 100,
                  divisions: 99,
                  value: value,
                  label: '${value.round()}',
                  onChanged: (next) => setLocal(() => value = next),
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(value.round()),
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      );
    },
  );
}

Future<void> _chooseThreshold(BuildContext context) async {
  final picked = await _pickThreshold(context, _threshold);
  if (picked == null) return;
  _threshold = picked.clamp(1, 100);
  await _save('imageUpscaleThreshold', '$_threshold');
}

Future<void> _chooseType(BuildContext context) async {
  final picked = await _pick<ImageUpscaleType>(
    context,
    _t('type'),
    ImageUpscaleType.values.map((type) => (type, _typeLabel(type), _typeDetail(type))).toList(),
  );
  if (picked == null || picked == _type) return;
  await _setType(picked);
}

Future<void> _chooseParam(BuildContext context) async {
  switch (_type) {
    case ImageUpscaleType.artcnn:
      final picked = await _pick<String>(context, _t('param'), [
        ('c4f16', 'C4F16', null),
        ('c4f32', 'C4F32', _t('slow_c4f32')),
      ]);
      if (picked == null) return;
      _param = picked;
    case ImageUpscaleType.anime4k:
      final picked = await _pick<String>(context, _t('param'), [
        ('s', 'S', null),
        ('m', 'M', _t('slow_m')),
        ('restore_s', 'Restore+S', null),
      ]);
      if (picked == null) return;
      _param = picked;
    case ImageUpscaleType.fsr1:
      final picked = await _chooseStops(context);
      if (picked == null) return;
      _param = picked.toStringAsFixed(2);
    default:
      return;
  }
  await _save('imageUpscaleParam', _param);
}

Future<double?> _chooseStops(BuildContext context) async {
  var value = double.tryParse(_param) ?? 0.2;
  value = value.clamp(0, 1);
  return showDialog<double>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('FSR1 stops'),
        content: StatefulBuilder(
          builder: (context, setLocal) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_t('fsr_hint')),
                Slider(
                  min: 0,
                  max: 1,
                  divisions: 20,
                  value: value,
                  label: value.toStringAsFixed(2),
                  onChanged: (next) => setLocal(() => value = next),
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(value),
            child: Text(MaterialLocalizations.of(context).okButtonLabel),
          ),
        ],
      );
    },
  );
}

Future<void> _chooseFactor(BuildContext context) async {
  final picked = await _pick<int>(
    context,
    _t('factor'),
    [
      for (final factor in [2, 3, 4, 5])
        (
          factor,
          '$factor×',
          factor == 3 || factor == 5 ? _t('factor_hint') : null,
        ),
      if (_scaleToScreen) (0, _t('screen_width'), _t('screen_scale_hint')),
    ],
  );
  if (picked == null) return;
  _factor = picked;
  await _save('imageUpscaleFactor', '$_factor');
}

Future<void> _chooseThreads(BuildContext context) async {
  final picked = await _pick<int>(
    context,
    _t('threads'),
    [for (var n = 1; n <= 10; n++) (n, '$n', n == 1 ? _t('threads_hint') : null)],
  );
  if (picked == null) return;
  _threads = picked;
  await _save('imageUpscaleThreads', '$_threads');
}

Future<void> _chooseDevice(BuildContext context) async {
  try {
    final listed = await listUpscaleGpus();
    _gpus = listed.map((gpu) => _Gpu(gpu.name, gpu.backend, gpu.vendor, gpu.device)).toList();
  } catch (_) {}
  final options = <(String, String, String?)>[
    ('cpu', _t('cpu'), null),
    for (final gpu in _gpus)
      ('gpu:${gpu.vendor}:${gpu.device}:${gpu.backend}:${gpu.name}', 'GPU: ${gpu.name}', _t('gpu_hint')),
  ];
  final picked = await _pick<String>(context, _t('device'), options);
  if (picked == null) return;
  if (picked == 'cpu') {
    await _setCpu();
    return;
  }
  for (final gpu in _gpus) {
    if ('gpu:${gpu.vendor}:${gpu.device}:${gpu.backend}:${gpu.name}' == picked) {
      await _setGpu(gpu);
      return;
    }
  }
}

Future<List<rust_upscale.UpscaleGpu>> listUpscaleGpus() {
  return rust_upscale.listUpscaleGpus();
}

Future<Uint8List> upscaleRgba({
  required Uint8List rgba,
  required int width,
  required int height,
  required int targetWidth,
  required int targetHeight,
  required String method,
  required String param,
  required String device,
  required int gpuVendor,
  required int gpuDevice,
  required String gpuName,
  required String gpuBackend,
}) async {
  final out = await rust_upscale.upscaleRgba(
    rgba: rgba,
    width: width,
    height: height,
    targetWidth: targetWidth,
    targetHeight: targetHeight,
    method: method,
    param: param,
    device: device,
    gpuVendor: gpuVendor,
    gpuDevice: gpuDevice,
    gpuName: gpuName,
    gpuBackend: gpuBackend,
  );
  return out.rgba;
}

Future<T?> _pick<T>(BuildContext context, String title, List<(T, String, String?)> options) {
  return showDialog<T>(
    context: context,
    builder: (context) {
      return SimpleDialog(
        title: Text(title),
        children: [
          for (final option in options)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(option.$1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(option.$2),
                  if (option.$3 != null)
                    Text(option.$3!, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
        ],
      );
    },
  );
}
