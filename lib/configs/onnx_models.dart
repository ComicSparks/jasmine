import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../basic/methods.dart';
import '../screens/components/images.dart';
import '../screens/components/reading_session.dart';
import 'spark_translate.dart';

// ---- 与应用相关的接口 ----

Future<String> _command(String request) => methods.onnxCommand(request);

Future<String> _load(String key) => methods.loadProperty(key);

Future<void> _save(String key, String value) => methods.saveProperty(key, value);

/// 放弃一次阅读还在排队的加工和翻译。
void endReading(String id) => methods.endReading(id);

/// 处理方式或参数变了，已经取过的图要重新取。
int imageProcessEpoch = 0;

void imageProcessChanged() {
  imageProcessEpoch++;
  resetPageImages();
  // 上色后的图和原图去字结果不同，其他方式都不受图片处理影响。
  if (imageTranslateErase == 'lama') translateChanged();
}

const _zh = {
  'title': '图片处理',
  'unsupported': '您的系统是 {platform}，不能导入 ONNX',
  'model': '图片处理',
  'none': '未选择，点击下载或导入',
  'process_none': '不加工',
  'translate_none': '不翻译',
  'params': '模型参数',
  'cache': '处理后的图片缓存',
  'cache_1': '1 天',
  'cache_3': '3 天',
  'cache_7': '7 天',
  'cache_30': '30 天',
  'cache_clear': '立刻清除',
  'cache_clear_ask': '清除处理后的图片缓存？',
  'cache_cleared': '已清除',
  'lama_need': '请先下载 LaMa',
  'kind_upscale': '放大',
  'kind_color': '黑白上色',
  'kind_detect': '文字和气泡检测',
  'kind_ocr': '文字识别',
  'kind_script': '文字脚本识别',
  'kind_inpaint': '去字',
  'kind_translate': '翻译模型',
  'kind_font': '字库',
  'section_upscale': '超分',
  'section_process': '图片加工',
  'section_translate': '翻译接口',
  'section_api': '接口设置',
  'section_model': '翻译模型',
  'section_parts': '翻译组件',
  'section_font': '字库',
  'font_hint': '不下载则使用系统字体',
  'section_settings': '设置',
  'installed': '已安装',
  'installed_empty': '还没有模型',
  'builtin': '内置模型',
  'import': '导入模型',
  'import_translate': '导入翻译模型',
  'importing': '正在检查模型…',
  'slow': '（极慢，不推荐）',
  'slower': '（较慢）',
  'import_hint': '选择 .onnx 文件。manga-light-colorizer 需要同时选择生成器和 SAM 编码器',
  'import_translate_hint': '同时选择编码器、解码器两个 .onnx 和 tokenizer.json',
  'imported': '已导入',
  'translate': '翻译',
  'translate_on': '开',
  'translate_off': '关',
  'translate_hint': '只处理阅读页。可以和超分或图片加工同时使用',
  'source': '原文',
  'source_auto': '自动',
  'source_ja': '日文',
  'source_zh': '中文',
  'source_ko': '韩文',
  'source_en': '英文',
  'target': '译文',
  'target_zh_cn': '简体中文',
  'target_zh_tw': '繁体中文',
  'target_ja': '日文',
  'target_ko': '韩文',
  'target_en': '英文',
  'mode_local': '本地模型（极慢，不推荐）',
  'mode_online': 'AI 接口',
  'mode_deepl': 'DeepL',
  'mode_google': 'Google',
  'mode_spark': '使用Ai点',
  'deepl_key': 'DeepL 密钥',
  'google_key': 'Google 密钥',
  'erase': '去字',
  'erase_none': '不去字',
  'erase_white': '涂白色',
  'erase_black': '半透明黑色',
  'erase_white_soft': '半透明白色',
  'erase_lama': 'LaMa（较慢）',
  'erase_custom': '自定义颜色',
  'font_color': '字体颜色',
  'font_black': '黑色',
  'font_white': '白色',
  'font_custom': '自定义颜色',
  'upscaling': '超分中',
  'processing': '图片处理中',
  'translating': '翻译中',
  'online_url': '接口地址',
  'online_key': '密钥',
  'online_model': '模型名',
  'online_hint': '按 OpenAI 兼容的对话接口发送整页文字',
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
  'required_mark': ' *',
  'settings_note_title': '说明',
  'translate_need_title': '请先下载组件',
  'note_mark_title': '星号',
  'note_mark': '名称后面的 * 是当前设置下必须下载的项目。翻译模型本身不标星号。',
  'note_download_title': '下载',
  'note_download': '翻译需要文字和气泡检测、hayai-ocr。翻译选了使用Ai点时要绑定 ai_key。原文为自动时还要文字脚本识别。LaMa 下载完成后才能选择 LaMa 去字。选了本地模型才需要下载或导入翻译模型。字库可以不下载，没有时用系统字体。组件没下载全时不能选择翻译，点击选择会提示还缺哪些。App 不提供禁止商用的模型下载地址，请提供 Hugging Face 的完整仓库名或自行导入。',
  'repo_ask': '输入仓库名',
  'repo_hint': 'App 不提供禁止商用的模型下载地址，请提供 Hugging Face 的完整仓库名或自行导入',
  'repo_mismatch': '仓库名不对',
  'note_mode_title': '翻译接口',
  'note_mode': '本地模型极慢，不推荐。DeepL 和 Google 要填写密钥。AI 接口要填写地址、密钥和模型名。这些内容都在「接口设置」里填写，没有选中的接口也可以先填好。',
  'note_erase_title': '去字',
  'note_erase': '译文叠加显示在图片上面，不修改图片，长按保存的图片没有译文。默认涂白色，再显示译文。也可以不去字，或涂半透明黑色、半透明白色、自定义颜色。LaMa 较慢，下载完成后才能选择。字体颜色可以选黑色、白色或自定义颜色。',
  'note_device_title': '设备',
  'note_device': '推理使用当前系统的默认 ML 设备。设备不可用或不支持的部分会回退到 CPU。iOS 目前只用 CPU。',
  'note_rename_title': '重命名',
  'note_rename': '重命名只改列表里显示的名字。程序按固定编号识别模型，改名不会换掉正在使用的模型，也不会影响下载和翻译。',
  'colorize_quota': '未发电每天只能上色 100 张',
  'colorize_used': '今天已上色 {used} / {limit}',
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
  final Map<String, dynamic> params;

  /// 第一个文件的完整路径。
  final String path;

  OnnxModel(Map<String, dynamic> map)
      : id = map['id'],
        name = map['name'],
        kind = map['kind'],
        size = map['size'],
        native = map['native'],
        fixed = map['fixed'],
        hasSam = map['hasSam'],
        license = map['license'],
        params = Map<String, dynamic>.from(map['params']),
        path = map['path'];

  bool get isUpscale => kind == 'upscale';

  bool get isProcess => kind == 'upscale' || kind == 'manga-colorization-v2' || kind == 'manga-light-colorizer';

  bool get isTranslate => kind == 'nllb-translate';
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

/// 不支持时，设置里不出现任何 ONNX 入口。
bool get onnxSupported => _supported;

/// 关于页的提示，支持时为 null。
String? get onnxNotice =>
    _supported || _platform.isEmpty ? null : onnxText('unsupported', {'platform': _platform});

/// 当前选择的模型。
String onnxModelId = '';
OnnxModel? onnxModel;

bool imageTranslate = false;
String imageTranslateModelName = '';
String imageTranslateSource = 'auto';
String imageTranslateTarget = 'zh-CN';
String imageTranslateMode = 'local';
String imageTranslateModel = '';
String imageTranslateUrl = '';
String imageTranslateKey = '';
String imageTranslateApiModel = '';
String imageTranslateDeepLKey = '';
String imageTranslateGoogleKey = '';
String imageTranslateAiKey = '';
String imageTranslateServerUrl = '';
String imageTranslateServerName = '';
String imageTranslateErase = 'white';
String imageTranslateColor = 'black';

const imageProcessCacheDefault = 3600 * 24 * 3;
int imageProcessCache = imageProcessCacheDefault;

Future<dynamic> onnxCall(String cmd, [Map<String, dynamic> args = const {}]) async =>
    jsonDecode(await _command(jsonEncode({'cmd': cmd, ...args})));

Future<OnnxState> loadOnnxState() async {
  final state = OnnxState(Map<String, dynamic>.from(await onnxCall('state')));
  onnxModel = state.find(onnxModelId);
  imageTranslateModelName = state.find(imageTranslateModel)?.name ?? '';
  _fontFiles = {
    for (final model in state.models)
      if (model.kind == 'font') model.id: model.path,
  };
  return state;
}

Future<void> loadImageProcessCache() async {
  final text = await _load('imageProcessCache');
  final seconds = int.tryParse(text) ?? imageProcessCacheDefault;
  imageProcessCache = {3600 * 24, 3600 * 24 * 3, 3600 * 24 * 7, 3600 * 24 * 30}.contains(seconds)
      ? seconds
      : imageProcessCacheDefault;
}

Future<void> cleanImageProcessCache([int? expire]) async {
  await onnxCall('cleanProcessCache', {'expire': expire ?? imageProcessCache});
}

Future<void> saveImageProcessCache(int seconds) async {
  imageProcessCache = seconds;
  await _save('imageProcessCache', '$seconds');
  await cleanImageProcessCache();
}

String imageProcessCacheLabel() => onnxText(switch (imageProcessCache) {
      86400 => 'cache_1',
      604800 => 'cache_7',
      2592000 => 'cache_30',
      _ => 'cache_3',
    });

Future<void> initOnnx() async {
  try {
    try {
      await loadImageProcessCache();
      await cleanImageProcessCache();
    } catch (_) {}
    final info = await onnxCall('info');
    _supported = info['supported'];
    _platform = info['platform'];
    if (!_supported) return;
    final text = await _load('imageProcessOnnx');
    if (text.isNotEmpty) {
      final saved = jsonDecode(text);
      onnxModelId = saved['model'] ?? '';
    }
    await loadTranslateSettings();
    await syncSparkServerUrl();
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
    }),
  );
  imageProcessChanged();
}

/// 选中模型。传 null 取消选择。
Future<void> selectOnnxModel(OnnxModel? model) async {
  onnxModelId = model?.id ?? '';
  onnxModel = model;
  await saveOnnxChoice();
}

bool onnxLamaReady(OnnxState? state) => state?.find('lama-manga') != null;

String onnxSize(int bytes) => '${(bytes / 1000000).toStringAsFixed(bytes < 10000000 ? 1 : 0)} MB';

String onnxKind(String kind) {
  if (kind == 'upscale') return onnxText('kind_upscale');
  if (kind == 'comic-text-and-bubble-detector') return onnxText('kind_detect');
  if (kind == 'hayai-ocr') return onnxText('kind_ocr');
  if (kind == 'image-script-identification') return onnxText('kind_script');
  if (kind == 'lama-inpaint') return onnxText('kind_inpaint');
  if (kind == 'nllb-translate') return onnxText('kind_translate');
  if (kind == 'font') return onnxText('kind_font');
  return onnxText('kind_color');
}

bool onnxIsProcessKind(String kind) =>
    kind == 'upscale' || kind == 'manga-colorization-v2' || kind == 'manga-light-colorizer';

/// 翻译流程里的组件：检测、识别、去字。翻译模型和字库另外列。
bool onnxIsTranslatePart(String kind) =>
    !onnxIsProcessKind(kind) && kind != 'nllb-translate' && kind != 'font';

/// 变化时只重新绘制。
final ValueNotifier<int> translateStyle = ValueNotifier(0);

/// 丢掉已有的译文，重新请求。磁盘里有缓存时不会再调用翻译接口。
void translateChanged() => clearTranslatedPages();

/// 阅读页是否要翻译。和超分、图片加工互不影响。
bool get imageTranslateActive => _supported && imageTranslate;

Color? translateHexColor(String text) =>
    text.startsWith('#') ? Color(int.parse('FF${text.substring(1)}', radix: 16)) : null;

Color get translateTextColor =>
    translateHexColor(imageTranslateColor) ?? Color(imageTranslateColor == 'white' ? 0xFFFFFFFF : 0xFF000000);

/// 已下载的字库文件和已经加载的字库。
Map<String, String> _fontFiles = const {};
final Set<String> _loadedFonts = {};

/// 当前译文的字库下载过就加载，没有时用系统字体。
Future<void> loadTranslateFont() async {
  final id = onnxFontId(imageTranslateTarget);
  final path = _fontFiles[id];
  if (path == null || _loadedFonts.contains(id)) return;
  try {
    final bytes = await File(path).readAsBytes();
    await (FontLoader('onnx-$id')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    _loadedFonts.add(id);
  } catch (err) {
    // 字库坏了不影响显示译文。
    debugPrint('translate font: $err');
  }
}

String? translateFont(String target) {
  final id = onnxFontId(target);
  return _loadedFonts.contains(id) && _fontFiles.containsKey(id) ? 'onnx-$id' : null;
}

Future<void> loadTranslateSettings() async {
  final source = await _load('imageTranslateSource');
  imageTranslateSource = {'ja', 'zh', 'ko', 'en'}.contains(source) ? source : 'auto';
  final target = await _load('imageTranslateTarget');
  imageTranslateTarget = {'zh-TW', 'ja', 'ko', 'en'}.contains(target) ? target : 'zh-CN';
  final mode = await _load('imageTranslateMode');
  imageTranslateMode = {'online', 'deepl', 'google', 'spark'}.contains(mode) ? mode : 'local';
  imageTranslateModel = await _load('imageTranslateModel');
  imageTranslateUrl = await _load('imageTranslateUrl');
  imageTranslateKey = await _load('imageTranslateKey');
  imageTranslateApiModel = await _load('imageTranslateApiModel');
  imageTranslateDeepLKey = await _load('imageTranslateDeepLKey');
  imageTranslateGoogleKey = await _load('imageTranslateGoogleKey');
  imageTranslateAiKey = await _load('imageTranslateAiKey');
  imageTranslateServerUrl = await _load('imageTranslateServerUrl');
  imageTranslateServerName = await _load('imageTranslateServerName');
  final erase = await _load('imageTranslateErase');
  imageTranslateErase = {'none', 'black', 'whiteSoft', 'lama'}.contains(erase) || RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(erase) ? erase : 'white';
  final color = await _load('imageTranslateColor');
  imageTranslateColor = color == 'white' || RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(color) ? color : 'black';
  imageTranslate = imageTranslateMode != 'local' || imageTranslateModel.isNotEmpty;
}

String translateModeLabel(String mode) => onnxText(switch (mode) {
      'online' => 'mode_online',
      'deepl' => 'mode_deepl',
      'google' => 'mode_google',
      'spark' => 'mode_spark',
      _ => 'mode_local',
    });

String translateEraseLabel(String erase) {
  if (erase.startsWith('#')) return erase;
  return onnxText(switch (erase) {
    'none' => 'erase_none',
    'black' => 'erase_black',
    'whiteSoft' => 'erase_white_soft',
    'lama' => 'erase_lama',
    _ => 'erase_white',
  });
}

String translateColorLabel(String color) {
  if (color == 'white') return onnxText('font_white');
  if (color.startsWith('#')) return color;
  return onnxText('font_black');
}

String onnxSlowName(String id, String kind, String name) {
  final marked = onnxMarkedName(id, name);
  if (kind == 'nllb-translate') return '$marked${onnxText('slow')}';
  if (kind == 'lama-inpaint') return '$marked${onnxText('slower')}';
  return marked;
}

/// 各接口自己的设置。没有选中的接口改了不影响译文。
const _apiSettings = {
  'imageTranslateUrl': 'online',
  'imageTranslateKey': 'online',
  'imageTranslateApiModel': 'online',
  'imageTranslateDeepLKey': 'deepl',
  'imageTranslateGoogleKey': 'google',
  'imageTranslateAiKey': 'spark',
  'imageTranslateServerUrl': 'spark',
  'imageTranslateServerName': 'spark',
};

/// 选翻译接口。`local` 加空的模型表示不翻译。
Future<void> saveTranslateChoice(String mode, String model) async {
  await _save('imageTranslateMode', mode);
  await _save('imageTranslateModel', model);
  await loadTranslateSettings();
  if (_supported) await loadOnnxState();
  translateChanged();
}

Future<void> saveTranslateSetting(String key, String value) async {
  final lama = imageTranslateErase == 'lama';
  await _save(key, value);
  await loadTranslateSettings();
  final owner = _apiSettings[key];
  if (owner != null && owner != imageTranslateMode) return;
  if (_supported) await loadOnnxState();
  final style = key == 'imageTranslateColor' ||
      (key == 'imageTranslateErase' && !lama && imageTranslateErase != 'lama');
  if (style) {
    // 涂色和字体颜色只影响绘制，译文不用重新取。
    translateStyle.value++;
  } else {
    translateChanged();
  }
}

String translateSourceLabel(String value) => onnxText(value == 'auto' ? 'source_auto' : 'source_$value');

String translateTargetLabel(String value) => onnxText(switch (value) {
      'zh-TW' => 'target_zh_tw',
      'ja' => 'target_ja',
      'ko' => 'target_ko',
      'en' => 'target_en',
      _ => 'target_zh_cn',
    });

String onnxFontId(String target) {
  switch (target) {
    case 'zh-TW':
      return 'noto-sans-cjk-tc';
    case 'ja':
      return 'noto-sans-cjk-jp';
    case 'ko':
      return 'noto-sans-cjk-kr';
    case 'en':
      return 'noto-sans';
    default:
      return 'noto-sans-cjk-sc';
  }
}

/// 当前设置下，翻译流程必须下载的项目。翻译模型本身不标星号。
bool onnxTranslateRequired(String id) {
  if (id == 'comic-text-and-bubble-detector') return true;
  if (id == 'lama-manga') return imageTranslateErase == 'lama';
  if (imageTranslateSource == 'auto' && id == 'image-script-identification') return true;
  if (id == 'hayai-ocr-v2.5-nova') return true;
  return false;
}

String onnxMarkedName(String id, String name) => onnxTranslateRequired(id) ? '$name${onnxText('required_mark')}' : name;

String onnxChoiceCaption() {
  final process = onnxModel?.name ?? onnxText('process_none');
  final translate = !imageTranslate
      ? onnxText('translate_none')
      : imageTranslateMode != 'local'
          ? translateModeLabel(imageTranslateMode)
          : (imageTranslateModelName.isEmpty ? imageTranslateModel : imageTranslateModelName);
  return '$process\n${onnxText('translate')}：$translate';
}

String onnxLicense(String license) {
  if (license.isEmpty) return '';
  final text = onnxText('license', {'name': license});
  return license.contains('NC') ? '$text（${onnxText('license_nc')}）' : text;
}

/// 当前是上色模型时，未发电且当天已满就不再请求上色。查询失败交给 Rust 拒绝。
Future<void> guardColorizeQuota() async {
  final model = onnxModel;
  if (model == null || model.isUpscale) return;
  try {
    final quota = Map<String, dynamic>.from(await onnxCall('colorizeQuota'));
    final used = (quota['used'] as num?)?.toInt() ?? 0;
    final limit = (quota['limit'] as num?)?.toInt() ?? 100;
    if (quota['pro'] != true && used >= limit) throw onnxText('colorize_quota');
  } catch (err) {
    if ('$err' == onnxText('colorize_quota')) rethrow;
  }
}

/// 未发电时显示当天已用张数。发电用户不显示。
Future<String?> loadColorizeQuotaCaption() async {
  try {
    final quota = Map<String, dynamic>.from(await onnxCall('colorizeQuota'));
    if (quota['pro'] == true) return null;
    final used = (quota['used'] as num?)?.toInt() ?? 0;
    final limit = (quota['limit'] as num?)?.toInt() ?? 100;
    return onnxText('colorize_used', {'used': '$used', 'limit': '$limit'});
  } catch (_) {
    return null;
  }
}
