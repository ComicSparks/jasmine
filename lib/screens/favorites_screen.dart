import 'package:flutter/material.dart';
import 'package:jasmine/basic/commons.dart';
import 'package:jasmine/basic/entities.dart';
import 'package:jasmine/basic/log.dart';
import 'package:jasmine/basic/methods.dart';
import 'package:jasmine/configs/content_convert.dart';
import 'package:jasmine/configs/is_pro.dart';
import 'package:jasmine/configs/login.dart';
import 'package:jasmine/screens/components/comic_pager.dart';

import 'components/right_click_pop.dart';

class FavoritesScreen extends StatefulWidget {
  final bool embedded;

  const FavoritesScreen({this.embedded = false, Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => FavoritesScreenState();
}

class FavoritesScreenState extends State<FavoritesScreen> {
  int _folderId = 0;
  int _pagerNonce = 0;
  bool _isLoading = true;
  bool _selecting = false;
  final Set<int> _selected = {};
  bool _downloading = false;

  final Map<int, String> _folderMap = {
    0: "全部",
  };

  _chooseFolder() async {
    int? f = await chooseMapDialog(
      context,
      values: _folderMap.map(
        (key, value) => MapEntry(key == 0 ? value : ccConvert(value), key),
      ),
      title: "选择文件夹",
    );
    if (f != null) {
      setState(() {
        _folderId = f;
        _selected.clear();
      });
    }
  }

  final _sortNameMap = {
    "mr": "收藏时间",
    "mp": "更新时间",
  };
  String _sort = "mr";

  _chooseSort() async {
    String? f = await chooseMapDialog(
      context,
      values: _sortNameMap.map((key, value) => MapEntry(value, key)),
      title: "选择排序",
    );
    if (f != null) {
      setState(() {
        _sort = f;
      });
      await methods.saveProperty("favorites_sort", f);
    }
  }

  void _toggleSelectMode() {
    if (!_selecting && !isPro) {
      defaultToast(context, "发电才能使用多选下载");
      return;
    }
    setState(() {
      _selecting = !_selecting;
      if (!_selecting) _selected.clear();
    });
  }

  Future<void> reload() async {
    if (!mounted) return;
    setState(() {
      _pagerNonce++;
    });
  }

  Future<void> _downloadSelected() async {
    if (!isPro) {
      defaultToast(context, "发电才能使用多选下载");
      return;
    }
    if (_selected.isEmpty) {
      defaultToast(context, "请先选择漫画");
      return;
    }
    if (_downloading) return;
    setState(() => _downloading = true);
    var ok = 0;
    try {
      for (final id in _selected.toList()) {
        final album = await methods.album(id, ignoreViewLog: true);
        final tasked = await methods.downloadById(id);
        final taskedIds = {
          for (final chapter in tasked?.chapters ?? const []) chapter.id,
        };
        final series = album.series.isEmpty
            ? [
                Series(
                  id: album.id,
                  name: album.name,
                  sort: "1",
                ),
              ]
            : album.series;
        final chapters = [
          for (final item in series)
            if (!taskedIds.contains(item.id))
              DownloadCreateChapter(
                id: item.id,
                name: item.name,
                sort: item.sort,
              ),
        ];
        if (chapters.isEmpty) continue;
        await methods.createDownload(DownloadCreate(
          album: DownloadCreateAlbum(
            id: album.id,
            name: album.name,
            author: album.author,
            tags: album.tags,
            works: album.works,
            description: album.description,
          ),
          chapters: chapters,
        ));
        ok++;
      }
      if (!mounted) return;
      defaultToast(context, ok == 0 ? "所选漫画已在下载列表" : "已加入下载 $ok 本");
      setState(() {
        _selecting = false;
        _selected.clear();
      });
    } catch (e) {
      if (mounted) defaultToast(context, "下载失败 : $e");
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  void initState() {
    for (var value in favData) {
      try {
        _folderMap[value.fid] = value.name;
      } catch (e) {
        debugPrient(e);
        defaultToast(context, "$e");
      }
    }
    _loadSort();
    super.initState();
  }

  Future<void> _loadSort() async {
    try {
      final sort = await methods.loadProperty("favorites_sort");
      if (sort.isNotEmpty && _sortNameMap.containsKey(sort)) {
        setState(() {
          _sort = sort;
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return rightClickPop(child: buildScreen(context), context: context);
  }

  Widget _folderButton() {
    final folderName = _folderMap[_folderId] ?? "全部";
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 120),
      child: InkWell(
        onTap: _chooseFolder,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.folder_copy_outlined, size: 18),
              const SizedBox(width: 6),
              Flexible(
                child: _folderId == 0
                    ? Text(folderName, overflow: TextOverflow.ellipsis)
                    : CcText(folderName, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _trailing() {
    return [
      _folderButton(),
      if (_selecting)
        TextButton(
          onPressed: _downloading ? null : _downloadSelected,
          child: Text(_downloading ? "下载中" : "下载 ${_selected.length}"),
        ),
      IconButton(
        tooltip: _selecting ? "取消多选" : "多选下载",
        onPressed: _toggleSelectMode,
        icon: Icon(_selecting ? Icons.close : Icons.library_add_check_outlined),
      ),
      IconButton(
        tooltip: "排序",
        onPressed: _chooseSort,
        icon: const Icon(Icons.sort),
      ),
    ];
  }

  Widget _toolbar() {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          const Spacer(),
          ..._trailing(),
        ],
      ),
    );
  }

  Widget _pager() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (loginStatus != LoginStatus.loginSuccess) {
      return const Center(child: Text("登录之后才能使用收藏夹喔"));
    }
    return ComicPager(
      key: Key("FAVOUR:$_folderId:$_sort:$_pagerNonce"),
      selecting: _selecting,
      selectedIds: _selected,
      trailing: widget.embedded ? _trailing() : null,
      onToggleSelect: (comic) {
        setState(() {
          if (!_selected.add(comic.id)) {
            _selected.remove(comic.id);
          }
        });
      },
      onPage: (int page) async {
        try {
          final response = await methods.favorites(_folderId, page, _sort);
          if (mounted) {
            setState(() {
              favData = response.folderList;
              for (final value in response.folderList) {
                _folderMap[value.fid] = value.name;
              }
            });
          }
          return InnerComicPage(total: response.total, list: response.list);
        } catch (e) {
          if (loginRejected(e)) {
            markLoginFailed("请登录");
          }
          rethrow;
        }
      },
    );
  }

  Widget buildScreen(BuildContext context) {
    if (widget.embedded) {
      final showPager = !_isLoading && loginStatus == LoginStatus.loginSuccess;
      return Column(
        children: [
          if (!showPager) _toolbar(),
          Expanded(child: _pager()),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text("收藏夹"),
        actions: [
          MaterialButton(
            onPressed: _chooseSort,
            child: Row(
              children: [
                const Icon(Icons.sort, size: 15),
                Container(width: 8),
                Text(_sortNameMap[_sort] ?? ""),
              ],
            ),
          ),
          MaterialButton(
            onPressed: _chooseFolder,
            child: Row(
              children: [
                const Icon(Icons.folder_copy_outlined, size: 15),
                Container(width: 8),
                _folderId == 0
                    ? Text(_folderMap[_folderId] ?? "")
                    : CcText(_folderMap[_folderId] ?? ""),
              ],
            ),
          ),
        ],
      ),
      body: _pager(),
    );
  }
}
