import 'dart:convert';

import '../basic/methods.dart';
import '../screens/components/images.dart';

// ---- 与应用相关的接口 ----

Future<String> _command(String request) => methods.onnxCommand(request);

Future<String> _load(String key) => methods.loadProperty(key);

Future<void> _save(String key, String value) => methods.saveProperty(key, value);

/// 处理方式或参数变了，已经取过的图要重新取。
void imageProcessChanged() => resetPageImages();

const _zh = {
  'title': 'ONNX 模型',
  'unsupported': '您的系统是 {platform}，不能导入 ONNX',
  'model': 'ONNX 模型',
  'none': '未选择，点击下载或导入',
  'params': '模型参数',
  'params_hint': '按模型保存',
  'device': '运行设备',
  'gpu_hint': '不可用或出错时会直接显示错误',
  'condition': '处理条件',
  'threshold': '临界值',
  'below': '小于 {n}%',
  'kind_upscale': '放大',
  'kind_color': '黑白上色',
  'installed': '已安装',
  'installed_empty': '还没有模型',
  'builtin': '内置模型',
  'import': '导入模型',
  'importing': '正在检查模型…',
  'import_hint': '选择 .onnx 文件。manga-light-colorizer 需要同时选择生成器和 SAM 编码器',
  'imported': '已导入',
  'rename': '重命名',
  'delete': '删除',
  'delete_ask': '删除“{name}”？',
  'download': '下载',
  'resume': '继续下载',
  'cancel': '取消',
  'stopping': '正在取消…',
  'discard': '删除未完成的下载',
  'license': '许可 {name}',
  'license_nc': '禁止商用',
  'prefix': '下载地址',
  'prefix_mirror': '镜像',
  'prefix_source': '源站',
  'prefix_custom': '自定义',
  'prefix_hint': '输入下载地址',
  'reset': '恢复默认参数',
  'factor': '输出倍数',
  'native': '模型本身是 {n} 倍，倍数不够时重复处理，最后缩放到输出倍数',
  'tile': '分块大小',
  'tile_off': '不分块',
  'tile_hint': '越小越省内存。不分块时大图可能因内存不足闪退',
  'signed': '数值范围 -1 到 1',
  'signed_hint': '默认是 0 到 1。结果明显过亮或发灰时打开',
  'size': '推理尺寸',
  'size_hint': '越大越清楚，也越慢、越占内存',
  'keep_luma': '保留原图明暗',
  'keep_luma_hint': '只取模型的颜色，线条和文字保持清晰',
  'skip_color': '跳过彩色图',
  'sam': '使用 SAM 特征',
  'sam_hint': '上色更准，速度更慢',
};

/// 界面文字，`{名字}` 由 `args` 替换。
String onnxText(String key, [Map<String, String> args = const {}]) {
  var text = _zh[key] ?? key;
  args.forEach((name, value) => text = text.replaceAll('{$name}', value));
  return text;
}

const onnxMirrorPrefix = 'https://hf-mirror.com';
const onnxSourcePrefix = 'https://huggingface.co';

String onnxPrefixKind(String prefix) {
  final value = prefix.trim();
  if (value.isEmpty || value == onnxMirrorPrefix) return 'mirror';
  if (value == onnxSourcePrefix) return 'source';
  return 'custom';
}

String onnxPrefixCaption(String prefix) {
  final value = prefix.trim().isEmpty ? onnxMirrorPrefix : prefix.trim();
  return '${onnxText('prefix_${onnxPrefixKind(value)}')}\n$value';
}

// ---- 四个应用相同 ----

class OnnxModel {
  final String id;
  final String name;
  final String kind;
  final int size;
  final int native;
  final bool fixed;
  final bool hasSam;
  final String license;
  final String mode;
  final Map<String, dynamic> params;

  OnnxModel(Map<String, dynamic> map)
      : id = map['id'],
        name = map['name'],
        kind = map['kind'],
        size = map['size'],
        native = map['native'],
        fixed = map['fixed'],
        hasSam = map['hasSam'],
        license = map['license'],
        mode = map['mode'],
        params = Map<String, dynamic>.from(map['params']);

  bool get isUpscale => kind == 'upscale';
}

class OnnxCatalogItem {
  final String id;
  final String name;
  final String repo;
  final String license;
  final String kind;
  final int size;
  final bool installed;
  final bool running;
  final bool stopping;
  final int done;
  final String error;

  OnnxCatalogItem(Map<String, dynamic> map)
      : id = map['id'],
        name = map['name'],
        repo = map['repo'],
        license = map['license'],
        kind = map['kind'],
        size = map['size'],
        installed = map['installed'],
        running = map['running'],
        stopping = map['stopping'],
        done = map['done'],
        error = map['error'];
}

class OnnxState {
  final String prefix;
  final List<OnnxModel> models;
  final List<OnnxCatalogItem> catalog;

  OnnxState(Map<String, dynamic> map)
      : prefix = map['prefix'],
        models = [for (final item in map['models']) OnnxModel(Map<String, dynamic>.from(item))],
        catalog = [for (final item in map['catalog']) OnnxCatalogItem(Map<String, dynamic>.from(item))];

  OnnxModel? find(String id) {
    for (final model in models) {
      if (model.id == id) return model;
    }
    return null;
  }
}

bool _supported = false;
String _platform = '';
String _gpu = '';

/// 不支持时，设置里不出现任何 ONNX 入口。
bool get onnxSupported => _supported;

/// GPU 后端名，空串表示只能用 CPU。
String get onnxGpu => _gpu;

/// 关于页的提示，支持时为 null。
String? get onnxNotice =>
    _supported || _platform.isEmpty ? null : onnxText('unsupported', {'platform': _platform});

/// 当前选择的模型。设备默认 CPU，条件默认跟随模型类型。
String onnxModelId = '';
OnnxModel? onnxModel;
String onnxDevice = 'cpu';
String onnxMode = 'always';
int onnxThreshold = 50;

Future<dynamic> onnxCall(String cmd, [Map<String, dynamic> args = const {}]) async =>
    jsonDecode(await _command(jsonEncode({'cmd': cmd, ...args})));

Future<OnnxState> loadOnnxState() async {
  final state = OnnxState(Map<String, dynamic>.from(await onnxCall('state')));
  onnxModel = state.find(onnxModelId);
  return state;
}

Future<void> initOnnx() async {
  try {
    final info = await onnxCall('info');
    _supported = info['supported'];
    _platform = info['platform'];
    _gpu = info['gpu'];
    if (!_supported) return;
    final text = await _load('imageProcessOnnx');
    if (text.isNotEmpty) {
      final saved = jsonDecode(text);
      onnxModelId = saved['model'] ?? '';
      onnxDevice = saved['device'] == 'gpu' && _gpu.isNotEmpty ? 'gpu' : 'cpu';
      onnxMode = saved['mode'] ?? 'always';
      onnxThreshold = ((saved['threshold'] as num?)?.toInt() ?? 50).clamp(1, 100);
    }
    await loadOnnxState();
  } catch (err) {
    // 初始化失败不影响应用启动，进入模型页时会显示具体错误。
    // ignore: avoid_print
    print('onnx: $err');
  }
}

Future<void> saveOnnxChoice() async {
  await _save(
    'imageProcessOnnx',
    jsonEncode({
      'model': onnxModelId,
      'device': onnxDevice,
      'mode': onnxMode,
      'threshold': onnxThreshold,
    }),
  );
  imageProcessChanged();
}

/// 选中模型。换成另一种类型时，条件回到这种类型的默认值。传 null 取消选择。
Future<void> selectOnnxModel(OnnxModel? model) async {
  if (model != null && onnxModel?.kind != model.kind) onnxMode = model.mode;
  onnxModelId = model?.id ?? '';
  onnxModel = model;
  await saveOnnxChoice();
}

String onnxSize(int bytes) => '${(bytes / 1000000).toStringAsFixed(bytes < 10000000 ? 1 : 0)} MB';

String onnxKind(String kind) => onnxText(kind == 'upscale' ? 'kind_upscale' : 'kind_color');

String onnxLicense(String license) {
  if (license.isEmpty) return '';
  final text = onnxText('license', {'name': license});
  return license.contains('NC') ? '$text（${onnxText('license_nc')}）' : text;
}
