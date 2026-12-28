import 'package:flutter/material.dart';
import 'package:jasmine/basic/commons.dart';
import 'package:jasmine/basic/methods.dart';
import 'package:jasmine/configs/download_thread_count.dart';
import 'package:jasmine/screens/components/content_loading.dart';
import 'package:jasmine/screens/download_import_screen.dart';

import 'components/comic_download_card.dart';
import 'components/floating_tab_bar.dart';
import 'components/right_click_pop.dart';
import 'download_album_screen.dart';
import 'downloads_exports_screen.dart';

class DownloadsScreen extends StatefulWidget {
  final bool embedded;

  const DownloadsScreen({this.embedded = false, Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => DownloadsScreenState();
}

class DownloadsScreenState extends State<DownloadsScreen> {
  static const _sortProperty = "download_list_sort";
  static const _sortDownload = "download";
  static const _sortView = "view";

  bool _loading = true;
  String _sort = _sortView;
  List<DownloadAlbum> _downloads = [];

  Future<void> reload() => _load();

  _load() async {
    setState(() {
      _loading = true;
    });
    try {
      _downloads = await methods.allDownloads(sort: _sort);
    } catch (_e) {
      // 极端情况才发生, 忽略
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  @override
  void initState() {
    _prepare();
    super.initState();
  }

  Future<void> _prepare() async {
    try {
      final saved = await methods.loadProperty(_sortProperty);
      if (saved == _sortDownload || saved == _sortView) {
        _sort = saved;
      }
    } catch (_) {}
    await _load();
  }

  Future<void> _chooseSort() async {
    final choose = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return SimpleDialog(
          title: const Text("排序"),
          children: [
            _sortOption(dialogContext, "下载时间", _sortDownload),
            _sortOption(dialogContext, "阅读时间", _sortView),
          ],
        );
      },
    );
    if (!mounted || choose == null || choose == _sort) {
      return;
    }
    _sort = choose;
    await methods.saveProperty(_sortProperty, choose);
    _load();
  }

  Widget _sortOption(BuildContext dialogContext, String label, String value) {
    final selected = _sort == value;
    return SimpleDialogOption(
      onPressed: () {
        Navigator.of(dialogContext).pop(value);
      },
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: selected
                ? Icon(
                    Icons.check,
                    size: 18,
                    color: Theme.of(dialogContext).colorScheme.primary,
                  )
                : null,
          ),
          Text(label),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return rightClickPop(child: buildScreen(context), context: context);
  }

  List<Widget> _actions() {
    return [
      IconButton(
        onPressed: _chooseSort,
        icon: const Icon(Icons.sort),
      ),
      threadCountButton(),
      exportButton(),
      importButton(),
      IconButton(
        onPressed: () async {
          await methods.renewAllDownloads();
          if (!_loading) {
            _load();
          }
        },
        icon: const Icon(Icons.autorenew),
      ),
    ];
  }

  Widget buildScreen(BuildContext context) {
    if (widget.embedded) {
      return Column(
        children: [
          SizedBox(
            height: 44,
            child: Row(
              children: [
                const Spacer(),
                ..._actions(),
              ],
            ),
          ),
          Expanded(child: _body()),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text("下载"),
        actions: _actions(),
      ),
      body: _body(),
    );
  }

  Widget _body(){
    if (_loading && _downloads.isEmpty) {
      return const ContentLoading(label: "加载中");
    }
    // if (_loading) 可以加个浮层, 极为短暂, 性价比比较低
    return _listView();
  }

  Widget _listView(){
     return ListView(
      padding: EdgeInsets.only(bottom: FloatingTabScope.of(context)),
      children: _downloads.map((e) => GestureDetector(
        key: Key("DOWNLOAD:${e.id}"),
        onTap: () {
          if (e.dlStatus == 3) {
            return;
          }
          Navigator.of(context).push(
            MaterialPageRoute(builder: (BuildContext context) {
              return DownloadAlbumScreen(e);
            }),
          );
        },
        onLongPress: () async {
          String? action = await chooseListDialog(context,
              values: ["删除"], title: "请选择");
          if (action != null && action == "删除") {
            await methods.deleteDownload(e.id);
            _load();
          }
        },
        child: ComicDownloadCard(e),
      ))
          .toList(),
    );
  }

  Widget importButton() {
    return IconButton(
      onPressed: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const DownloadImportScreen(),
          ),
        );
        _load();
      },
      icon: const Icon(
        Icons.drive_folder_upload,
      ),
    );
  }

  Widget exportButton() {
    return IconButton(
      onPressed: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const DownloadsExportScreen(),
          ),
        );
        _load();
      },
      icon: const Icon(
        Icons.sim_card_download_outlined,
      ),
    );
  }

  Widget threadCountButton() {
    return MaterialButton(
      onPressed: () async {
        await chooseDownloadThread(context);
        setState(() {});
      },
      minWidth: 0,
      child: Text(
        "$downloadThreadCount线程",
      ),
    );
  }
}
