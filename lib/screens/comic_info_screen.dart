import 'package:flutter/material.dart';
import 'package:jasmine/basic/commons.dart';
import 'package:jasmine/basic/methods.dart';
import 'package:jasmine/basic/navigator.dart';
import 'package:jasmine/configs/content_convert.dart';
import 'package:jasmine/configs/login.dart';
import 'package:jasmine/screens/comic_search_screen.dart';
import 'package:jasmine/screens/components/comic_info_card.dart';
import 'package:jasmine/screens/components/comic_list.dart';
import 'package:jasmine/screens/components/item_builder.dart';

import '../configs/ignore_view_log.dart';
import 'comic_download_screen.dart';
import 'comic_reader_screen.dart';
import 'components/comic_comments_list.dart';
import 'components/continue_read_button.dart';
import 'components/expanding_detail_bar.dart';
import 'components/my_flat_button.dart';
import 'components/right_click_pop.dart';
import 'components/text_tabs.dart';

class ComicInfoScreen extends StatefulWidget {
  final int comicId;
  final ComicBasic? simple;

  const ComicInfoScreen(this.comicId, this.simple, {Key? key})
      : super(key: key);

  @override
  State<StatefulWidget> createState() => _ComicInfoScreenState();
}

class _ComicInfoScreenState extends State<ComicInfoScreen> with RouteAware {
  var _favouriteLoading = false;
  var _tabIndex = 0;
  final _scroll = ScrollController();
  var _titleExpanded = false;
  late Future<AlbumResponse> _albumFuture = methods.album(
    widget.comicId,
    ignoreViewLog: currentIgnoreVewLog(),
  );
  late Future<ViewLog?> _viewFuture = methods.findViewLog(widget.comicId);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  void _onScroll() {
    final expanded = _scroll.offset > detailTitleRevealOffset;
    if (expanded != _titleExpanded) {
      setState(() => _titleExpanded = expanded);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context)!);
  }

  @override
  void didPopNext() {
    setState(() {
      _viewFuture = methods.findViewLog(widget.comicId);
    });
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return rightClickPop(child: buildScreen(context), context: context);
  }

  Widget buildScreen(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            top: detailBarCollapsedHeight(context),
            child: SingleChildScrollView(
              controller: _scroll,
              child: Column(
                children: [
            widget.simple != null
                ? FutureBuilder(
                    future: _albumFuture,
                    builder: (a, b) {
                      if (b.connectionState != ConnectionState.done) {
                        return ComicInfoCard(widget.simple!, link: true, flat: true);
                      }
                      return Container();
                    })
                : Container(),
            ItemBuilder(
              future: _albumFuture,
              onRefresh: () async {
                setState(() {
                  _albumFuture = methods.album(
                    widget.comicId,
                    ignoreViewLog: currentIgnoreVewLog(),
                  );
                });
              },
              successBuilder: (
                BuildContext context,
                AsyncSnapshot<AlbumResponse> snapshot,
              ) {
                AlbumResponse album = snapshot.requireData;

                final tabLabels = [
                  '章节 (${album.series.length})',
                  '评论 (${album.commentTotal})',
                  '推荐 (${album.relatedList.length})',
                ];

                final _views = [
                  _ComicSerials(
                    albumToSimple(album, widget.simple),
                    album,
                    _viewFuture,
                  ),
                  ComicCommentsList(mode: "manhua", aid: widget.comicId),
                  _ComicRelatedList(album.relatedList),
                ];

                return Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ComicInfoCard(
                      albumToSimple(album, widget.simple),
                      link: true,
                      flat: true,
                    ),
                    _buildTags(album.tags),
                    ...(album.description.isEmpty
                        ? []
                        : [
                            softDivider(context),
                            Container(
                              padding: const EdgeInsets.all(10),
                              child: SelectableText(album.description),
                            ),
                          ]),
                    softDivider(context),
                    TextTabs(
                      labels: tabLabels,
                      index: _tabIndex,
                      onChanged: (val) {
                        setState(() {
                          _tabIndex = val;
                        });
                      },
                      equalWidth: true,
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 46),
                        child: _views[_tabIndex],
                      ),
                    ),
                  ],
                );
              },
            ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ExpandingDetailBar(
            expanded: _titleExpanded,
            title: widget.simple != null
                ? CcText(widget.simple?.name ?? "")
                : FutureBuilder(
                    future: _albumFuture,
                    builder: (BuildContext context,
                        AsyncSnapshot<AlbumResponse> snapshot) {
                      if (snapshot.connectionState != ConnectionState.done ||
                          snapshot.hasError) {
                        return const Text("");
                      }
                      return CcText(snapshot.requireData.name);
                    },
                  ),
            actions: [
              FutureBuilder(
                future: _albumFuture,
                builder: (
                  BuildContext context,
                  AsyncSnapshot<AlbumResponse> snapshot,
                ) {
                  if (snapshot.connectionState != ConnectionState.done ||
                      snapshot.hasError) {
                    return Container();
                  }
                  return IconButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (BuildContext context) {
                          return ComicDownloadScreen(
                            snapshot.requireData,
                          );
                        }),
                      );
                    },
                    icon: const Icon(Icons.download),
                  );
                },
              ),
              FutureBuilder(
                future: _albumFuture,
                builder: (
                  BuildContext context,
                  AsyncSnapshot<AlbumResponse> snapshot,
                ) {
                  if (snapshot.hasError ||
                      snapshot.connectionState != ConnectionState.done) {
                    return Container();
                  }
                  if (_favouriteLoading) {
                    return IconButton(
                      onPressed: () {},
                      icon: const Icon(
                        Icons.sync,
                      ),
                    );
                  }
                  return IconButton(
                    onPressed: () {
                      _changeFavourite(snapshot.requireData);
                    },
                    icon: Icon(
                      snapshot.requireData.isFavorite
                          ? Icons.bookmark
                          : Icons.bookmark_border,
                    ),
                  );
                },
              ),
            ],
          ),
          ),
        ],
      ),
    );
  }

  Widget _buildTags(List<String> tags) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return Container(
          width: constraints.maxWidth,
          padding: const EdgeInsets.all(10),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: tags.map((e) {
              final scheme = Theme.of(context).colorScheme;
              return InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (BuildContext context) {
                      return ComicSearchScreen(initKeywords: e);
                    }),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: CcText(
                    e,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Future _changeFavourite(AlbumResponse data) async {
    setState(() {
      _favouriteLoading = true;
    });
    try {
      await methods.setFavorite(data.id);
      setState(() {
        data.isFavorite = !data.isFavorite;
      });
      defaultToast(context, "收藏成功");
      if (data.isFavorite && favData.isNotEmpty) {
        var j = favData.map((i) {
          return MapEntry(ccConvert(i.name), i.fid);
        }).toList();
        j.add(const MapEntry("默认 / 不移动", 0));
        var v = await chooseMapDialog<int>(
          context,
          title: "移动到资料夹",
          values: Map.fromEntries(j),
        );
        if (v != null && v != 0) {
          await methods.comicFavoriteFolderMove(data.id, v);
        }
        defaultToast(context, "移动成功");
      }
    } finally {
      setState(() {
        _favouriteLoading = false;
      });
    }
  }
}

class _ComicSerials extends StatefulWidget {
  final ComicBasic comicSimple;
  final AlbumResponse album;
  final Future<ViewLog?> viewFuture;

  const _ComicSerials(this.comicSimple, this.album, this.viewFuture);

  @override
  State<StatefulWidget> createState() => _ComicSerialsState();
}

class _ComicSerialsState extends State<_ComicSerials> {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(height: 20),
        ContinueReadButton(
          viewFuture: widget.viewFuture,
          album: widget.album,
          onChoose: _onChoose,
        ),
        widget.album.series.isEmpty ? _buildOneButton() : _buildSeries(),
      ],
    );
  }

  Widget _buildOneButton() {
    return MyFlatButton(
      title: "开始阅读",
      onPressed: () {
        _push(
          widget.comicSimple,
          widget.album.series,
          widget.comicSimple.id,
          0,
        );
      },
    );
  }

  Widget _buildSeries() {
    return _buildSeriesWrap();
  }

  Widget _buildSeriesWrap() {
    return Container(
      padding: const EdgeInsets.all(10),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.spaceAround,
        children: widget.album.series.map((e) {
          return MaterialButton(
            elevation:
                Theme.of(context).colorScheme.brightness == Brightness.light
                    ? 1
                    : 0,
            focusElevation: 0,
            onPressed: () {
              _push(widget.comicSimple, widget.album.series, e.id, 0);
            },
            color: Theme.of(context).colorScheme.brightness == Brightness.light
                ? Colors.white
                : Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.color
                    ?.withOpacity(.17),
            child: CcBuilder(
              (context) => Text(
                e.sort +
                    (e.name == "" ? "" : (" - ${ccConvert(e.name)}")),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSeriesList() {
    return Container(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: widget.album.series.map((e) {
          return MaterialButton(
            elevation:
                Theme.of(context).colorScheme.brightness == Brightness.light
                    ? 1
                    : 0,
            focusElevation: 0,
            onPressed: () {
              _push(widget.comicSimple, widget.album.series, e.id, 0);
            },
            color: Theme.of(context).colorScheme.brightness == Brightness.light
                ? Colors.white
                : Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.color
                    ?.withOpacity(.17),
            child: CcBuilder(
              (context) => Text(
                e.sort +
                    (e.name == "" ? "" : (" - ${ccConvert(e.name)}")),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  void _push(
    ComicBasic comic,
    List<Series> series,
    int seriesId,
    int initRank,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ComicReaderScreen(
          comic: comic,
          series: series,
          chapterId: seriesId,
          initRank: initRank,
          loadChapter: methods.chapter,
        ),
      ),
    );
  }

  void _onChoose(int epOrder, int pictureRank) {
    _push(
      widget.comicSimple,
      widget.album.series,
      epOrder,
      pictureRank,
    );
  }
}

class _ComicRelatedList extends StatefulWidget {
  final List<ComicBasic> relatedList;

  const _ComicRelatedList(this.relatedList);

  @override
  State<StatefulWidget> createState() => _ComicRelatedListState();
}

class _ComicRelatedListState extends State<_ComicRelatedList>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: ComicList(data: widget.relatedList, inScroll: true),
    );
  }
}
