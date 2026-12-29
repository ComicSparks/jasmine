import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../configs/onnx_models.dart';
import 'components/images.dart';
import 'components/right_click_pop.dart';

void _toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 5)));
}

Future<bool> _confirm(BuildContext context, String text) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(text),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    ),
  );
  return ok == true;
}

Future<String?> _input(BuildContext context, String title, String value, {String? hint}) {
  final controller = TextEditingController(text: value);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(helperText: hint, helperMaxLines: 3),
        onSubmitted: (text) => Navigator.of(context).pop(text),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(controller.text),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    ),
  );
}

Future<String?> _choosePrefix(BuildContext context, String current) {
  final kind = onnxPrefixKind(current);
  Widget option(String id, String title, String subtitle) => SimpleDialogOption(
        onPressed: () => Navigator.of(context).pop(id),
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: kind == id ? const Icon(Icons.check) : null,
        ),
      );
  return showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(onnxText('prefix')),
      children: [
        option('mirror', onnxText('prefix_mirror'), onnxMirrorPrefix),
        option('source', onnxText('prefix_source'), onnxSourcePrefix),
        option(
          'custom',
          onnxText('prefix_custom'),
          kind == 'custom' ? current : onnxText('prefix_hint'),
        ),
      ],
    ),
  );
}

/// 下载、导入和选择模型。
class OnnxModelsScreen extends StatefulWidget {
  const OnnxModelsScreen({super.key});

  @override
  State<OnnxModelsScreen> createState() => _OnnxModelsScreenState();
}

class _OnnxModelsScreenState extends State<OnnxModelsScreen> {
  OnnxState? _state;
  Object? _error;
  Timer? _timer;
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final state = await loadOnnxState();
      // 还没选过模型时，刚装好的直接选中，不用再点一次。
      final before = _state?.models.map((model) => model.id).toSet();
      if (before != null && onnxModelId.isEmpty) {
        final added = state.models.where((model) => !before.contains(model.id));
        if (added.isNotEmpty) await selectOnnxModel(added.first);
      }
      if (!mounted) return;
      setState(() {
        _state = state;
        _error = null;
      });
      final running = state.catalog.any((item) => item.running);
      if (!running) {
        _timer?.cancel();
        _timer = null;
      } else {
        _timer ??= Timer.periodic(const Duration(milliseconds: 500), (_) => _refresh());
      }
    } catch (err) {
      _timer?.cancel();
      _timer = null;
      if (mounted) setState(() => _error = err);
    }
  }

  Future<bool> _run(String cmd, [Map<String, dynamic> args = const {}]) async {
    var ok = true;
    try {
      await onnxCall(cmd, args);
    } catch (err) {
      ok = false;
      if (mounted) _toast(context, errorText(err));
    }
    await _refresh();
    return ok;
  }

  Future<void> _import() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: true,
      dialogTitle: onnxText('import'),
    );
    final paths = [for (final file in picked?.files ?? const <PlatformFile>[]) if (file.path != null) file.path!];
    if (paths.isEmpty || !mounted) return;
    setState(() => _importing = true);
    final ok = await _run('import', {'paths': paths, 'name': ''});
    if (Platform.isAndroid || Platform.isIOS) {
      // 手机上选文件会先复制一份到缓存目录，模型很大，用完就删。
      await FilePicker.platform.clearTemporaryFiles();
    }
    if (!mounted) return;
    setState(() => _importing = false);
    if (ok) _toast(context, onnxText('imported'));
  }

  Future<void> _select(OnnxModel? model) async {
    await selectOnnxModel(model);
    if (mounted) setState(() {});
  }

  Future<void> _rename(OnnxModel model) async {
    final name = await _input(context, onnxText('rename'), model.name);
    if (name != null) await _run('rename', {'id': model.id, 'name': name});
  }

  Future<void> _delete(OnnxModel model) async {
    if (!await _confirm(context, onnxText('delete_ask', {'name': model.name}))) return;
    if (await _run('delete', {'id': model.id}) && model.id == onnxModelId) await _select(null);
  }

  Future<void> _editPrefix() async {
    final current = _state?.prefix ?? '';
    final choice = await _choosePrefix(context, current);
    if (choice == null || !mounted) return;
    if (choice == 'mirror') {
      await _run('prefix', {'value': onnxMirrorPrefix});
      return;
    }
    if (choice == 'source') {
      await _run('prefix', {'value': onnxSourcePrefix});
      return;
    }
    final value = await _input(
      context,
      onnxText('prefix_custom'),
      onnxPrefixKind(current) == 'custom' ? current : '',
      hint: onnxText('prefix_hint'),
    );
    if (value != null) await _run('prefix', {'value': value});
  }

  @override
  Widget build(BuildContext context) =>
      rightClickPop(child: _buildScreen(context), context: context, canPop: true);

  Widget _buildScreen(BuildContext context) {
    final state = _state;
    return Scaffold(
      appBar: AppBar(
        title: Text(onnxText('title')),
        actions: [
          IconButton(
            tooltip: onnxText('import'),
            onPressed: _importing || state == null ? null : _import,
            icon: const Icon(Icons.file_open_outlined),
          ),
        ],
      ),
      body: state == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Padding(padding: const EdgeInsets.all(24), child: Text(errorText(_error!))),
            )
          : SafeArea(
              child: ListView(
                children: [
                  if (_importing) ...[
                    const LinearProgressIndicator(),
                    ListTile(title: Text(onnxText('importing'))),
                  ],
                  _label(onnxText('installed')),
                  if (state.models.isEmpty)
                    ListTile(title: Text(onnxText('installed_empty')), subtitle: Text(onnxText('import_hint'))),
                  for (final model in state.models) _model(model),
                  if (state.catalog.any((item) => !item.installed)) _label(onnxText('builtin')),
                  for (final item in state.catalog)
                    if (!item.installed) _catalog(item),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.link),
                    title: Text(onnxText('prefix')),
                    subtitle: Text(onnxPrefixCaption(state.prefix)),
                    onTap: _editPrefix,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.primary)),
      );

  Widget _model(OnnxModel model) {
    final details = [
      onnxKind(model.kind),
      if (model.isUpscale) '${model.native}×',
      onnxSize(model.size),
      if (model.license.isNotEmpty) onnxLicense(model.license),
    ];
    final selected = model.id == onnxModelId;
    return ListTile(
      leading: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_off,
        color: selected ? Theme.of(context).colorScheme.primary : null,
      ),
      title: Text(model.name),
      subtitle: Text(details.join(' · ')),
      onTap: () => _select(model),
      trailing: PopupMenuButton<void Function()>(
        onSelected: (action) => action(),
        itemBuilder: (context) => [
          PopupMenuItem(
            value: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (context) => OnnxParamsScreen(model: model)),
              );
              await _refresh();
            },
            child: Text(onnxText('params')),
          ),
          PopupMenuItem(value: () => _rename(model), child: Text(onnxText('rename'))),
          PopupMenuItem(value: () => _delete(model), child: Text(onnxText('delete'))),
        ],
      ),
    );
  }

  Widget _catalog(OnnxCatalogItem item) {
    final started = item.running || item.done > 0;
    return ListTile(
      leading: const Icon(Icons.cloud_download_outlined),
      title: Text(item.name),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${onnxKind(item.kind)} · ${onnxSize(item.size)} · ${onnxLicense(item.license)}'),
          Text(item.repo),
          if (started) ...[
            const SizedBox(height: 6),
            LinearProgressIndicator(value: item.size == 0 ? null : (item.done / item.size).clamp(0.0, 1.0)),
            const SizedBox(height: 4),
            Text('${onnxSize(item.done)} / ${onnxSize(item.size)}'),
          ],
          if (item.error.isNotEmpty)
            Text(item.error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (started && !item.running)
            IconButton(
              tooltip: onnxText('discard'),
              onPressed: () => _run('discard', {'id': item.id}),
              icon: const Icon(Icons.delete_outline),
            ),
          TextButton(
            onPressed: item.stopping
                ? null
                : () => _run(item.running ? 'cancel' : 'download', {'id': item.id}),
            child: Text(onnxText(
              item.stopping
                  ? 'stopping'
                  : item.running
                      ? 'cancel'
                      : started
                          ? 'resume'
                          : 'download',
            )),
          ),
        ],
      ),
    );
  }
}

/// 一个模型的参数，改完立即保存。
class OnnxParamsScreen extends StatefulWidget {
  final OnnxModel model;

  const OnnxParamsScreen({required this.model, super.key});

  @override
  State<OnnxParamsScreen> createState() => _OnnxParamsScreenState();
}

class _OnnxParamsScreenState extends State<OnnxParamsScreen> {
  late OnnxModel _model = widget.model;

  Map<String, dynamic> get _params => _model.params;

  Future<void> _send(String cmd, Map<String, dynamic> args) async {
    try {
      await onnxCall(cmd, {'id': _model.id, ...args});
      if (_model.id == onnxModelId) imageProcessChanged();
    } catch (err) {
      if (mounted) _toast(context, errorText(err));
    }
    try {
      // 以保存后的值为准，超出范围的输入会被修正。
      final saved = (await loadOnnxState()).find(_model.id);
      if (mounted && saved != null) setState(() => _model = saved);
    } catch (_) {}
  }

  void _set(String key, dynamic value) {
    setState(() => _params[key] = value);
    _send('params', {'params': _params});
  }

  @override
  Widget build(BuildContext context) =>
      rightClickPop(child: _buildScreen(context), context: context, canPop: true);

  Widget _buildScreen(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_model.name)),
      body: SafeArea(
        child: ListView(
          children: [
            if (_model.isUpscale) ...[
              _factor(),
              if (!_model.fixed) _choice('tile', 'tile_hint', const [0, 128, 192, 256, 384, 512]),
              _toggle('signed', 'signed_hint'),
            ] else ...[
              _choice('size', 'size_hint', const [384, 512, 576, 640, 768, 896, 1024]),
              _toggle('keep_luma', 'keep_luma_hint'),
              _toggle('skip_color', null),
              if (_model.hasSam) _toggle('sam', 'sam_hint'),
            ],
            const Divider(),
            ListTile(
              leading: const Icon(Icons.restore),
              title: Text(onnxText('reset')),
              onTap: () => _send('reset', const {}),
            ),
          ],
        ),
      ),
    );
  }

  Widget _factor() {
    final value = (_params['factor'] as num).toDouble().clamp(1.0, 5.0);
    return ListTile(
      title: Text('${onnxText('factor')}：${value.toStringAsFixed(1)}×'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Slider(
            min: 1,
            max: 5,
            divisions: 40,
            value: value,
            label: value.toStringAsFixed(1),
            onChanged: (next) => setState(() => _params['factor'] = next),
            onChangeEnd: (next) => _set('factor', double.parse(next.toStringAsFixed(1))),
          ),
          Text(onnxText('native', {'n': '${_model.native}'})),
        ],
      ),
    );
  }

  Widget _choice(String key, String hint, List<int> values) {
    final current = (_params[key] as num).toInt();
    String label(int value) => value == 0 ? onnxText('tile_off') : '$value';
    return ListTile(
      title: Text(onnxText(key)),
      subtitle: Text(onnxText(hint)),
      trailing: DropdownButton<int>(
        value: current,
        underline: const SizedBox.shrink(),
        items: [
          for (final value in {...values, current}.toList()..sort())
            DropdownMenuItem(value: value, child: Text(label(value))),
        ],
        onChanged: (value) {
          if (value != null) _set(key, value);
        },
      ),
    );
  }

  Widget _toggle(String key, String? hint) {
    return SwitchListTile(
      title: Text(onnxText(key)),
      subtitle: hint == null ? null : Text(onnxText(hint)),
      value: _params[key] == true,
      onChanged: (value) => _set(key, value),
    );
  }
}
