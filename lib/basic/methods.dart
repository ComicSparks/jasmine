import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge.dart' show Int64List;
import 'package:jasmine/basic/comic_seal.dart';
import 'package:jasmine/basic/log.dart';
import 'package:jasmine/src/rust/api/jasmine.dart' as rust;
import 'package:jasmine/src/rust/api/types.dart' as frb;

import 'entities.dart';

export 'entities.dart';

const methods = Methods._();

class HostOptions {
  final List<String> official;
  final List<String> custom;

  const HostOptions({
    required this.official,
    required this.custom,
  });

  factory HostOptions.fromJson(Map<String, dynamic> json) {
    return HostOptions(
      official: _hostStrings(json["official"]),
      custom: _hostStrings(json["custom"]),
    );
  }

  List<String> get visible {
    final seen = <String>{};
    final hosts = <String>[];
    for (final host in [...official, ...custom]) {
      if (seen.add(host)) {
        hosts.add(host);
      }
    }
    return hosts;
  }

  bool isCustom(String host) => custom.contains(host);
}

List<String> _hostStrings(dynamic value) {
  if (value is! List) {
    return [];
  }
  return value.map((item) => "$item").where((item) => item.isNotEmpty).toList();
}

class UpdateShuntsResult {
  final bool apiOk;
  final bool cdnOk;
  final String apiError;
  final String cdnError;
  final String apiHost;
  final String cdnHost;

  const UpdateShuntsResult({
    required this.apiOk,
    required this.cdnOk,
    required this.apiError,
    required this.cdnError,
    required this.apiHost,
    required this.cdnHost,
  });

  factory UpdateShuntsResult.fromJson(Map<String, dynamic> json) {
    return UpdateShuntsResult(
      apiOk: json["api_ok"] == true,
      cdnOk: json["cdn_ok"] == true,
      apiError: "${json["api_error"] ?? ""}",
      cdnError: "${json["cdn_error"] ?? ""}",
      apiHost: "${json["api_host"] ?? ""}",
      cdnHost: "${json["cdn_host"] ?? ""}",
    );
  }

  String get message {
    final api = apiOk ? "API 分流已更新" : "API 分流更新失败：$apiError";
    final cdn = cdnOk ? "图片分流已更新" : "图片分流更新失败：$cdnError";
    return "$api\n$cdn";
  }
}

int _n(dynamic value) {
  if (value is int) return value;
  return int.parse("$value");
}

Map<String, dynamic> _comicSimpleMap(frb.ComicSimple comic) => {
      "id": _n(comic.id),
      "author": comic.author,
      "description": comic.description,
      "name": comic.name,
      "image": comic.image,
      "category": {"id": comic.category.id, "title": comic.category.title},
      "category_sub": {
        "id": comic.categorySub.id,
        "title": comic.categorySub.title,
      },
      "update_at": comic.updateAt == null ? null : _n(comic.updateAt),
      "addtime": comic.addtime == null ? null : _n(comic.addtime),
    };

ComicsResponse _comics(frb.ComicsResponse rsp) {
  final response = ComicsResponse.fromJson({
    "search_query": rsp.searchQuery,
    "total": _n(rsp.total),
    "redirect_aid": rsp.redirectAid == null ? null : _n(rsp.redirectAid),
    "content": rsp.content.map(_comicSimpleMap).toList(),
  });
  for (final comic in response.content) {
    comic.sealed = matchComicSealedByRules(comic);
  }
  return response;
}

Map<String, dynamic> _seriesMap(frb.Series series) => {
      "id": _n(series.id),
      "name": series.name,
      "sort": series.sort,
    };

Map<String, dynamic> _badgeMap(frb.Badge badge) => {
      "content": badge.content,
      "name": badge.name,
      "id": badge.id,
    };

Map<String, dynamic> _commentMap(frb.Comment comment) => {
      "AID": _n(comment.aid),
      "CID": _n(comment.cid),
      "UID": _n(comment.uid),
      "username": comment.username,
      "nickname": comment.nickname,
      "likes": _n(comment.likes),
      "gender": comment.gender,
      "update_at": comment.updateAt,
      "addtime": comment.addtime,
      "parent_CID": _n(comment.parentCid),
      "expinfo": {
        "level_name": comment.expinfo.levelName,
        "level": _n(comment.expinfo.level),
        "nextLevelExp": _n(comment.expinfo.nextLevelExp),
        "exp": comment.expinfo.exp,
        "expPercent": comment.expinfo.expPercent,
        "uid": _n(comment.expinfo.uid),
        "badges": comment.expinfo.badges.map(_badgeMap).toList(),
      },
      "name": comment.name,
      "content": comment.content,
      "photo": comment.photo,
      "spoiler": _n(comment.spoiler),
      "replys": comment.replys.map(_commentMap).toList(),
    };

Favorite _favorite(frb.Favorite rsp) {
  return Favorite.fromJson({
    "list": rsp.list.map(_comicSimpleMap).toList(),
    "total": _n(rsp.total),
    "count": _n(rsp.count),
    "folder_list": rsp.folderList
        .map((item) => {
              "FID": _n(item.fid),
              "UID": _n(item.uid),
              "name": item.name,
            })
        .toList(),
  });
}

Map<String, dynamic> _selfInfoMap(frb.SelfInfo info) => {
      "uid": _n(info.uid),
      "username": info.username,
      "email": info.email,
      "emailverified": info.emailverified,
      "photo": info.photo,
      "fname": info.fname,
      "gender": info.gender,
      "message": info.message,
      "coin": _n(info.coin),
      "album_favorites": _n(info.albumFavorites),
      "s": info.s,
      "level_name": info.levelName,
      "level": _n(info.level),
      "nextLevelExp": _n(info.nextLevelExp),
      "exp": info.exp,
      "expPercent": info.expPercent,
      "badges": info.badges.map(_badgeMap).toList(),
      "album_favorites_max": _n(info.albumFavoritesMax),
    };

Map<String, dynamic> _gameMap(frb.Game game) => {
      "gid": _n(game.gid),
      "title": game.title,
      "description": game.description,
      "tags": game.tags,
      "link": game.link,
      "link_title": game.linkTitle,
      "photo": game.photo,
      "type": game.gameType,
      "categories": {"name": game.categories.name, "slug": game.categories.slug},
      "update_at": _n(game.updateAt),
      "total_clicks": _n(game.totalClicks),
      "order_rank": _n(game.orderRank),
      "status": _n(game.status),
      "show_lang": game.showLang,
    };

class Methods {
  const Methods._();

  static const _channel = MethodChannel("methods");

  Future init() {
    return rust.initDart();
  }

  Future init2() {
    return rust.initDart2();
  }

  Future autoClean() {
    return rust.autoClean();
  }

  Future setMetricsVersion(String version) {
    return rust.setMetricsVersion(version: version);
  }

  Future<Map<String, String>> configLinks() async {
    final rsp = await rust.configLinks();
    final decoded = jsonDecode(rsp);
    if (decoded is! Map) {
      return {};
    }
    return decoded.map((key, value) => MapEntry("$key", "$value"));
  }

  Future<Map<String, dynamic>> appConfig() async {
    final rsp = await rust.appConfig();
    final decoded = jsonDecode(rsp);
    if (decoded is! Map) {
      return {};
    }
    return Map<String, dynamic>.from(decoded);
  }

  /// ONNX 模型管理，请求和返回都是 JSON。
  Future<String> onnxCommand(String request) {
    return rust.onnxCommand(request: request);
  }

  Future<String> loadProperty(String propertyKey) {
    return rust.loadProperty(k: propertyKey);
  }

  Future<String> getStartupImagePath() {
    return rust.getStartupImagePath();
  }

  Future saveStartupImage(String base64Data) {
    return rust.saveStartupImage(base64Data: base64Data);
  }

  Future deleteStartupImage() {
    return rust.deleteStartupImage();
  }

  Future<ComicsResponse> comics(String slug, SortBy sortBy, int page) async {
    return _comics(await rust.comics(
      categoriesSlug: slug,
      sortBy: sortBy.value,
      page: page,
    ));
  }

  Future<ComicsResponse> comicSearch(
    String searchQuery,
    SortBy sortBy,
    int page,
  ) async {
    return _comics(await rust.comicSearch(
      searchQuery: searchQuery,
      sortBy: sortBy.value,
      page: page,
    ));
  }

  Future<ComicsResponse> pageViewLog(int page) async {
    final rsp = await rust.pageViewLog(page: page);
    return ComicsResponse.fromJson({
      "search_query": rsp.searchQuery,
      "total": _n(rsp.total),
      "redirect_aid": rsp.redirectAid == null ? null : _n(rsp.redirectAid),
      "content": rsp.content.map(_comicSimpleMap).toList(),
    });
  }

  Future<dynamic> deleteViewLogByComicId(int comicId) async {
    return rust.deleteViewLogByComicId(comicId: comicId);
  }

  Future<CategoriesResponse> categories() async {
    final rsp = await rust.categories();
    return CategoriesResponse.fromJson({
      "categories": rsp.categories
          .map((item) => {
                "id": _n(item.id),
                "name": item.name,
                "slug": item.slug,
                "total_albums": _n(item.totalAlbums),
                "type": item.typeField,
              })
          .toList(),
      "blocks": rsp.blocks
          .map((item) => {"title": item.title, "content": item.content})
          .toList(),
    });
  }

  Future saveImageFileToGallery(String path) {
    return _channel.invokeMethod("saveImageFileToGallery", path);
  }

  Future saveProperty(String key, String v) {
    return rust.saveProperty(k: key, v: v);
  }

  Future deleteProperty(String key) {
    return rust.deleteProperty(k: key);
  }

  Future<AlbumResponse> album(int id, {bool ignoreViewLog = false}) async {
    final rsp = await rust.album(id: id, ignoreViewLog: ignoreViewLog);
    return AlbumResponse.fromJson({
      "id": _n(rsp.id),
      "name": rsp.name,
      "author": rsp.author,
      "images": rsp.images,
      "description": rsp.description,
      "total_views": _n(rsp.totalViews),
      "likes": _n(rsp.likes),
      "series": rsp.series.map(_seriesMap).toList(),
      "series_id": _n(rsp.seriesId),
      "comment_total": _n(rsp.commentTotal),
      "tags": rsp.tags,
      "works": rsp.works,
      "related_list": rsp.relatedList
          .map((item) => {
                "id": _n(item.id),
                "author": item.author,
                "description": item.description,
                "name": item.name,
                "image": item.image,
              })
          .toList(),
      "liked": rsp.liked,
      "is_favorite": rsp.isFavorite,
      "addtime": rsp.addtime == null ? null : _n(rsp.addtime),
    });
  }

  Future<ChapterResponse> chapter(int id) async {
    final rsp = await rust.chapter(id: id);
    return ChapterResponse.fromJson({
      "id": _n(rsp.id),
      "series": rsp.series.map(_seriesMap).toList(),
      "tags": rsp.tags,
      "name": rsp.name,
      "images": rsp.images,
      "series_id": _n(rsp.seriesId),
      "is_favorite": rsp.isFavorite,
      "liked": rsp.liked,
    });
  }

  Future<CommentPage> forum(String? mode, int? aid, int? uid, int page) async {
    final rsp = await rust.forum(mode: mode, aid: aid, uid: uid, page: page);
    return CommentPage.fromJson({
      "list": rsp.list.map(_commentMap).toList(),
      "total": _n(rsp.total),
    });
  }

  Future<Favorite> favorites(int folderId, int page, String o) async {
    return _favorite(await rust.favorites(folderId: folderId, page: page, o: o));
  }

  Future<Favorite> favoritesForExport(int folderId, int page, String o) async {
    return _favorite(
      await rust.favoritesForExport(folderId: folderId, page: page, o: o),
    );
  }

  Future<String> writeFavoritesXlsx(
    String dir,
    List<Map<String, dynamic>> rows, {
    String? filenameHint,
  }) {
    return rust.writeFavoritesXlsx(
      dir: dir,
      rows: rows
          .map(
            (row) => frb.ExportFavoriteRow(
              jmCode: "${row["jm_code"] ?? ""}",
              title: "${row["title"] ?? ""}",
              author: "${row["author"] ?? ""}",
              description: "${row["description"] ?? ""}",
              categoryTitle: "${row["category_title"] ?? ""}",
              categorySubTitle: "${row["category_sub_title"] ?? ""}",
              updateAt: row["update_at"] is int ? row["update_at"] as int : null,
              addtime: row["addtime"] is int ? row["addtime"] as int : null,
            ),
          )
          .toList(),
      filenameHint: filenameHint,
    );
  }

  Future<Favorite> favorite() async {
    return _favorite(await rust.favorite());
  }

  Future<ActionResponse> setFavorite(int aid) async {
    final rsp = await rust.setFavorite(aid: aid);
    return ActionResponse.fromJson({
      "status": rsp.status,
      "msg": rsp.msg,
      "type": rsp.actionType,
    });
  }

  Future createFavoriteFolder(String name) {
    return rust.createFavoriteFolder(name: name);
  }

  Future deleteFavoriteFolder(int folderId) {
    return rust.deleteFavoriteFolder(id: folderId);
  }

  Future comicFavoriteFolderMove(int comicId, int folderId) {
    return rust.comicFavoriteFolderMove(comicId: comicId, folderId: folderId);
  }

  Future renameFavoriteFolder(int folderId, String name) {
    return rust.renameFavoriteFolder(folderId: folderId, name: name);
  }

  Future<GamePage> games(int page) async {
    final rsp = await rust.games(page: page);
    return GamePage.fromJson({
      "games": rsp.games.map(_gameMap).toList(),
      "games_total": "${rsp.gamesTotal}",
      "categories": rsp.categories
          .map((item) => {"name": item.name, "slug": item.slug})
          .toList(),
      "hot_games": rsp.hotGames.map(_gameMap).toList(),
    });
  }

  Future updateViewLog(int id, int lastViewChapterId, int lastViewPage) {
    return rust.updateViewLog(
      id: id,
      lastViewChapterId: lastViewChapterId,
      lastViewPage: lastViewPage,
    );
  }

  Future<ViewLog?> findViewLog(int id) async {
    final map = await rust.findViewLog(id: id);
    if (map == null) {
      return null;
    }
    return ViewLog.fromJson({
      "id": _n(map.id),
      "author": map.author,
      "description": map.description,
      "name": map.name,
      "last_view_time": _n(map.lastViewTime),
      "last_view_chapter_id": _n(map.lastViewChapterId),
      "last_view_page": _n(map.lastViewPage),
    });
  }

  Future cleanAllCache() {
    return rust.cleanAllCache();
  }

  Future<String> jm3x4Cover(int comicId) {
    return rust.jm3X4Cover(comicId: comicId);
  }

  Future<String> jmSquareCover(int comicId) {
    return rust.jmSquareCover(comicId: comicId);
  }

  /// 一页最先显示的图：处理过的直接返回结果，否则只取原图。
  Future<frb.PageSource> jmPageSource(int id, String imageName, {String reading = ''}) {
    return rust.jmPageSource(id: id, imageName: imageName, reading: reading);
  }

  /// 原图已经显示后超分或加工，返回要显示的文件。
  Future<String> jmPageProcess(int id, String imageName, {String reading = ''}) {
    return rust.jmPageProcess(id: id, imageName: imageName, reading: reading);
  }

  /// 翻译一页，返回叠加层用的 JSON。
  Future<String> translateJmPageImage(int id, String imageName, {String reading = ''}) {
    return rust.translateJmPageImage(id: id, imageName: imageName, reading: reading);
  }

  /// 放弃这次阅读还在排队的加工和翻译。
  void endReading(String reading) {
    rust.endReading(reading: reading);
  }

  Future deleteJmPageImageCache(int id, String imageName) {
    return rust.deleteJmPageImageCache(id: id, imageName: imageName);
  }

  Future<String> jmPhotoImage(String imageName) {
    return rust.jmPhotoImage(imageName: imageName);
  }

  Future<ImageSize> imageSize(String path) async {
    final rsp = await rust.imageSize(path: path);
    return ImageSize.fromJson({"w": rsp.w, "h": rsp.h});
  }

  Future httpGet(String versionUrl) {
    return rust.httpGet(url: versionUrl);
  }

  Future<String> loadApiHost() {
    return rust.loadApiHost();
  }

  Future<String> loadCdnHost() {
    return rust.loadCdnHost();
  }

  Future saveApiHost(String choose) {
    return rust.saveApiHost(host: choose);
  }

  Future saveCdnHost(String choose) {
    return rust.saveCdnHost(host: choose);
  }

  Future<HostOptions> loadApiHostOptions() async {
    final rsp = await rust.loadApiHostOptions();
    return HostOptions(official: rsp.official, custom: rsp.custom);
  }

  Future<HostOptions> loadCdnHostOptions() async {
    final rsp = await rust.loadCdnHostOptions();
    return HostOptions(official: rsp.official, custom: rsp.custom);
  }

  Future<String> addApiHostCustom(String host) {
    return rust.addApiHostCustom(host: host);
  }

  Future removeApiHostCustom(String host) {
    return rust.removeApiHostCustom(host: host);
  }

  Future<String> addCdnHostCustom(String host) {
    return rust.addCdnHostCustom(host: host);
  }

  Future removeCdnHostCustom(String host) {
    return rust.removeCdnHostCustom(host: host);
  }

  Future<UpdateShuntsResult> updateShunts() async {
    final rsp = await rust.updateShunts();
    return UpdateShuntsResult(
      apiOk: rsp.apiOk,
      cdnOk: rsp.cdnOk,
      apiError: rsp.apiError,
      cdnError: rsp.cdnError,
      apiHost: rsp.apiHost,
      cdnHost: rsp.cdnHost,
    );
  }

  Future<PreLoginResponse> preLogin() async {
    final rsp = await rust.preLogin();
    return PreLoginResponse.fromJson({
      "pre_set": rsp.preSet,
      "pre_login": rsp.preLogin,
      "self_info": rsp.selfInfo == null ? null : _selfInfoMap(rsp.selfInfo!),
      "message": rsp.message,
    });
  }

  Future<SelfInfo> login(String username, String password) async {
    return SelfInfo.fromJson(
      _selfInfoMap(await rust.login(username: username, password: password)),
    );
  }

  Future logout() {
    return rust.logout();
  }

  Future<CommentResponse> commentResponse(int aid, String comment) {
    return this.comment(aid, comment);
  }

  Future<CommentResponse> comment(int aid, String comment) async {
    final rsp = await rust.comment(aid: aid, comment: comment);
    return CommentResponse.fromJson({
      "msg": rsp.msg,
      "status": rsp.status,
      "aid": _n(rsp.aid),
      "cid": _n(rsp.cid),
      "spoiler": rsp.spoiler,
    });
  }

  Future<CommentResponse> childComment(
    int aid,
    String comment,
    int? commentId,
  ) async {
    final rsp = await rust.childComment(
      aid: aid,
      comment: comment,
      commentId: commentId ?? 0,
    );
    return CommentResponse.fromJson({
      "msg": rsp.msg,
      "status": rsp.status,
      "aid": _n(rsp.aid),
      "cid": _n(rsp.cid),
      "spoiler": rsp.spoiler,
    });
  }

  Future<String> loadUsername() {
    return rust.loadUsername();
  }

  Future<String> loadLastLoginUsername() {
    return rust.loadLastLoginUsername();
  }

  Future<String> loadPassword() {
    return rust.loadPassword();
  }

  Future clearViewLog() {
    return rust.clearViewLog();
  }

  Future<List<SearchHistory>> lastSearchHistories(int count) async {
    final rsp = await rust.lastSearchHistories(limit: count);
    return rsp
        .map(
          (item) => SearchHistory.fromJson({
            "search_query": item.searchQuery,
            "last_search_time": _n(item.lastSearchTime),
          }),
        )
        .toList();
  }

  /// 下载列表。sort 为 download 或 view，空字符串按阅读时间。
  Future<List<DownloadAlbum>> allDownloads({String sort = ""}) async {
    final rsp = await rust.allDownloads(sort: sort);
    return rsp
        .map(
          (item) => DownloadAlbum.fromJson({
            "id": _n(item.id),
            "name": item.name,
            "author": item.author,
            "tags": item.tags,
            "works": item.works,
            "description": item.description,
            "dl_square_cover_status": item.dlSquareCoverStatus,
            "dl_3x4_cover_status": item.dl3X4CoverStatus,
            "dl_status": item.dlStatus,
            "image_count": item.imageCount,
            "dled_image_count": item.dledImageCount,
          }),
        )
        .toList();
  }

  /// 寻找下载
  Future<DownloadCreate?> downloadById(int id) async {
    final map = await rust.downloadById(id: id);
    if (map == null) {
      return null;
    }
    return DownloadCreate.fromJson({
      "album": {
        "id": _n(map.album.id),
        "name": map.album.name,
        "author": map.album.author,
        "tags": map.album.tags,
        "works": map.album.works,
        "description": map.album.description,
      },
      "chapters": map.chapters
          .map((item) => {
                "id": _n(item.id),
                "name": item.name,
                "sort": item.sort,
              })
          .toList(),
    });
  }

  /// 创建下载
  Future<dynamic> createDownload(DownloadCreate create) {
    return rust.createDownload(
      create: frb.DownloadCreate(
        album: frb.DownloadCreateAlbum(
          id: create.album.id,
          name: create.album.name,
          author: create.album.author,
          tags: create.album.tags,
          works: create.album.works,
          description: create.album.description,
        ),
        chapters: create.chapters
            .map(
              (item) => frb.DownloadCreateChapter(
                id: item.id,
                name: item.name,
                sort: item.sort,
              ),
            )
            .toList(),
      ),
    );
  }

  /// 下载图片列表
  Future<List<DlImage>> dlImageByChapterId(int id) async {
    final rsp = await rust.dlImageByChapterId(chapterId: id);
    return rsp
        .map(
          (item) => DlImage.fromJson({
            "album_id": _n(item.albumId),
            "chapter_id": _n(item.chapterId),
            "image_index": _n(item.imageIndex),
            "name": item.name,
            "key": item.key,
            "dl_status": item.dlStatus,
            "width": item.width,
            "height": item.height,
          }),
        )
        .toList();
  }

  Future<dynamic> deleteDownload(int id) {
    return rust.deleteDownload(id: id);
  }

  Future<dynamic> renewAllDownloads() {
    return rust.renewAllDownloads();
  }

  /// 获取安卓的屏幕刷新率
  Future<List<String>> loadAndroidModes() async {
    return List.of(await _channel.invokeMethod("androidGetModes"))
        .map((e) => "$e")
        .toList();
  }

  /// 设置安卓的屏幕刷新率
  Future setAndroidMode(String androidDisplayMode) {
    return _channel
        .invokeMethod("androidSetMode", {"mode": androidDisplayMode});
  }

  /// 获取安卓的版本
  Future<int> androidGetVersion() async {
    if (Platform.isAndroid) {
      return await _channel.invokeMethod("androidGetVersion", {});
    }
    return 0;
  }

  bool get _supportDownloadNotification {
    return Platform.isAndroid;
  }

  Future<bool> showDownloadNotification({
    required String title,
    required String text,
    required int progress,
    required int max,
  }) async {
    if (!_supportDownloadNotification) {
      return false;
    }
    final result = await _channel.invokeMethod("showDownloadNotification", {
      "title": title,
      "text": text,
      "progress": progress,
      "max": max,
    });
    return result == true;
  }

  Future<void> cancelDownloadNotification() async {
    if (!_supportDownloadNotification) {
      return;
    }
    await _channel.invokeMethod("cancelDownloadNotification", {});
  }

  Future export_jm_jpegs(List<int> idList, String path, bool deleteExported) {
    return rust.exportJmJpegs(
      comicId: Int64List.fromList(idList),
      dir: path,
      deleteExported: deleteExported,
    );
  }

  Future export_jm_zip(List<int> idList, String path, bool deleteExported) {
    return rust.exportJmZip(
      comicId: Int64List.fromList(idList),
      dir: path,
      deleteExported: deleteExported,
    );
  }

  Future export_jm_zip_single(
      int id, String folder, String? rename, bool deleteExported) {
    return rust.exportJmZipSingle(
      id: id,
      folder: folder,
      rename: rename,
      deleteExported: deleteExported,
    );
  }

  Future export_jm_jpegs_zip_single(
      int id, String folder, String? rename, bool deleteExported) {
    return rust.exportJmJpegsZipSingle(
      id: id,
      folder: folder,
      rename: rename,
      deleteExported: deleteExported,
    );
  }

  Future export_jm_jmi(List<int> idList, String path, bool deleteExported) {
    return rust.exportJmJmi(
      comicId: Int64List.fromList(idList),
      dir: path,
      deleteExported: deleteExported,
    );
  }

  Future export_jm_jmi_single(
      int id, String folder, String? rename, bool deleteExported) {
    return rust.exportJmJmiSingle(
      id: id,
      folder: folder,
      rename: rename,
      deleteExported: deleteExported,
    );
  }

  Future export_cbzs_zip_single(
      int id, String folder, String? rename, bool deleteExported) {
    return rust.exportCbzsZipSingle(
      id: id,
      folder: folder,
      rename: rename,
      deleteExported: deleteExported,
    );
  }

  Future export_jm_pdf(int id, String folder, bool deleteExported) {
    return rust.exportJmPdf(
      comicId: Int64List.fromList([id]),
      dir: folder,
      deleteExported: deleteExported,
    );
  }

  Future export_jm_pdf2(int id, String folder, bool deleteExported) {
    return rust.exportJmPdf2(
      comicId: Int64List.fromList([id]),
      dir: folder,
      deleteExported: deleteExported,
    );
  }

  Future export_jm_epub(List<int> idList, String path, bool deleteExported) {
    return rust.exportJmEpub(
      comicId: Int64List.fromList(idList),
      dir: path,
      deleteExported: deleteExported,
    );
  }

  Future export_jm_epub_single(
      int id, String folder, String? rename, bool deleteExported) {
    return rust.exportJmEpubSingle(
      id: id,
      folder: folder,
      rename: rename,
      deleteExported: deleteExported,
    );
  }

  Future import_jm_zip(String path) {
    debugPrient(path);
    return rust.importJmZip(path: path);
  }

  Future import_jm_jmi(String path) {
    debugPrient(path);
    return rust.importJmJmi(path: path);
  }

  Future import_jm_dir(String path) {
    debugPrient(path);
    return rust.importJmDir(path: path);
  }

  Future<IsPro> isPro() async {
    final rsp = await rust.isPro();
    return IsPro.fromJson({"is_pro": rsp.isPro, "expire": _n(rsp.expire)});
  }

  Future<ProInfoAll> proInfoAll() async {
    final rsp = await rust.proInfoAll();
    return ProInfoAll.fromJson({
      "pro_info_af": {
        "is_pro": rsp.proInfoAf.isPro,
        "expire": _n(rsp.proInfoAf.expire),
      },
      "pro_info_pat": {
        "is_pro": rsp.proInfoPat.isPro,
        "pat_id": rsp.proInfoPat.patId,
        "bind_uid": rsp.proInfoPat.bindUid,
        "request_delete": _n(rsp.proInfoPat.requestDelete),
        "re_bind": _n(rsp.proInfoPat.reBind),
        "error_type": rsp.proInfoPat.errorType,
        "error_msg": rsp.proInfoPat.errorMsg,
        "access_key": rsp.proInfoPat.accessKey,
      },
    });
  }

  Future reloadPro() {
    return rust.reloadPro();
  }

  Future inputCdKey(String cdKey) {
    return rust.inputCdKey(cdKey: cdKey);
  }

  Future<String> referralCall(String payload) {
    return rust.referralCall(payload: payload);
  }

  Future checkPat(String accessKey) {
    return rust.checkPat(accessKey: accessKey);
  }

  Future bindPatAccount(String accessKey, String username) {
    return rust.bindPatAccount(accessKey: accessKey, username: username);
  }

  Future reloadPatAccount() {
    return rust.reloadPatAccount();
  }

  Future clearPat() {
    return rust.clearPat();
  }

  Future<int> load_download_thread() async {
    return _n(await rust.loadDownloadThread());
  }

  Future set_download_thread(int count) {
    return rust.setDownloadThread(count: count);
  }

  Future clearAllSearchLog() {
    return rust.clearAllSearchLog();
  }

  Future clearASearchLog(String log) {
    return rust.clearASearchLog(content: log);
  }

  Future setProxy(String url) {
    return rust.setProxy(url: url);
  }

  Future<String> getProxy() {
    return rust.getProxy();
  }

  Future webDavSync(dynamic params) {
    final map = params is Map ? params : jsonDecode("$params");
    return rust.syncWebdav(
      url: "${map["url"] ?? ""}",
      username: "${map["username"] ?? ""}",
      password: "${map["password"] ?? ""}",
      direction: "${map["direction"] ?? "Merge"}",
    );
  }

  Future<String> iosGetDocumentDir() async {
    return await _channel.invokeMethod("iosGetDocumentDir");
  }

  Future<String> iosGetApplicationSupportDir() async {
    return await _channel.invokeMethod("iosGetApplicationSupportDir");
  }

  Future<String> androidDataLocal() async {
    return await _channel.invokeMethod("dataLocal");
  }

  Future<String> androidDefaultExportsDir() async {
    return await _channel.invokeMethod("androidDefaultExportsDir");
  }

  Future<String> getDownloadAndExportTo() {
    return rust.getDownloadAndExportTo();
  }

  Future<String> getHomeDir() {
    return rust.getHomeDir();
  }

  Future setDownloadAndExportTo(String path) {
    return rust.setDownloadAndExportTo(path: path);
  }

  Future<int> ping(String idx) async {
    debugPrient("PING API $idx");
    return _n(await rust.pingServer(host: idx));
  }

  Future<int> pingCdn(String idx) async {
    debugPrient("PING CDN $idx");
    return _n(await rust.pingCdn(host: idx));
  }

  Future mkdirs(String path) {
    return rust.mkdirs(folder: path);
  }

  Future androidMkdirs(String path) async {
    return await _channel.invokeMethod("androidMkdirs", path);
  }

  Future<String> picturesDir() async {
    return await _channel.invokeMethod("picturesDir");
  }

  Future<String> copyPictureToFolder(String folder, String path) async {
    await rust.copyPictureToFolder(folder: folder, path: path);
    return "";
  }

  Future<String> getProServerName() {
    return rust.getProServerName();
  }

  Future setProServerName(String serverName) {
    return rust.setProServerName(name: serverName);
  }

  Future<bool> verifyAuthentication() async {
    return await _channel.invokeMethod("verifyAuthentication");
  }

  Future<String> daily(int uid) {
    return rust.daily(userId: uid);
  }

  Future<WeekData> week(int page) async {
    final rsp = await rust.week(page: page);
    return WeekData.fromJson({
      "categories": rsp.categories
          .map((item) => {"id": item.id, "time": item.time, "title": item.title})
          .toList(),
      "type": rsp.typeField
          .map((item) => {"id": item.id, "title": item.title})
          .toList(),
    });
  }

  Future<WeekFilterResponse> weekFilter(
      String categoryId, String typeId, int page) async {
    final rsp = await rust.weekFilter(
      categoryId: categoryId,
      typeId: typeId,
      page: page,
    );
    return WeekFilterResponse.fromJson({
      "list": rsp.list.map(_comicSimpleMap).toList(),
      "total": _n(rsp.total),
    });
  }
}
