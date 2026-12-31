import 'package:flutter/material.dart';
import 'package:jasmine/configs/login.dart';
import 'package:jasmine/screens/about_screen.dart';
import 'package:jasmine/screens/comments_screen.dart';
import 'package:jasmine/screens/components/avatar.dart';
import 'package:jasmine/screens/pro_oh_screen.dart';
import 'package:jasmine/screens/pro_screen.dart';
import 'package:jasmine/screens/components/recommend_links_panel.dart';
import 'package:jasmine/screens/settings_screen.dart';
import '../basic/platform.dart';
import '../configs/content_convert.dart';
import '../configs/daily_sign.dart';
import '../configs/hide_me_shelf_nav.dart';
import '../configs/is_pro.dart';
import 'components/app_nav.dart';
import 'components/badge.dart';
import 'components/floating_tab_bar.dart';
import 'components/me_style.dart';

class UserScreen extends StatefulWidget {
  const UserScreen({Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => _UserScreenState();
}

class _UserScreenState extends State<UserScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    loginEvent.subscribe(_setState);
    proEvent.subscribe(_setState);
    dailySignEvent.subscribe(_setState);
    hideMeShelfNavEvent.subscribe(_setState);
    super.initState();
  }

  @override
  void dispose() {
    loginEvent.unsubscribe(_setState);
    proEvent.unsubscribe(_setState);
    dailySignEvent.unsubscribe(_setState);
    hideMeShelfNavEvent.unsubscribe(_setState);
    super.dispose();
  }

  void _setState(_) {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final accent = Theme.of(context).colorScheme.primary;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.only(
            top: 8,
            bottom: FloatingTabScope.of(context),
          ),
          children: [
            const RecommendLinksPanel(),
            const MeGroupLabel("账号"),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: _buildCard(),
            ),
            if (!currentHideMeShelfNav()) ...[
              const SizedBox(height: 12),
              MeCardGroup(
                children: [
                  MeRow(
                    icon: Icons.favorite_outline,
                    color: accent,
                    label: "在线收藏",
                    onTap: () => goShelfTab(0),
                  ),
                  MeRow(
                    icon: Icons.download_outlined,
                    color: accent,
                    label: "离线下载",
                    onTap: () => goShelfTab(1),
                  ),
                  MeRow(
                    icon: Icons.history,
                    color: accent,
                    label: "浏览记录",
                    onTap: () => goShelfTab(2),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            MeCardGroup(
              children: [
                MeRow(
                  icon: Icons.forum_outlined,
                  color: accent,
                  label: "讨论区",
                  onTap: () {
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (BuildContext context) {
                        return const CommentsScreen();
                      },
                    ));
                  },
                ),
              ],
            ),
            const MeGroupLabel("系统"),
            MeCardGroup(
              children: [
                MeRow(
                  icon: isPro ? Icons.offline_bolt : Icons.offline_bolt_outlined,
                  color: Colors.orange.shade700,
                  label: "发电",
                  subtitle: isPro ? "发电中" : null,
                  onTap: () {
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (BuildContext context) {
                        return normalPlatform
                            ? const ProScreen()
                            : const ProOhScreen();
                      },
                    ));
                  },
                ),
                MeRow(
                  icon: Icons.settings_outlined,
                  color: accent,
                  label: "设置",
                  onTap: () {
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (BuildContext context) {
                        return const SettingsScreen();
                      },
                    ));
                  },
                ),
                if (normalPlatform)
                  MeRow(
                    icon: Icons.info_outline,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    label: "关于",
                    badge: const VersionBadged(child: SizedBox(width: 8, height: 8)),
                    onTap: () {
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (BuildContext context) {
                          return const AboutScreen();
                        },
                      ));
                    },
                  ),
              ],
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildCard() {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: _buildCardBody(),
      ),
    );
  }

  Widget _buildCardBody() {
    switch (loginStatus) {
      case LoginStatus.notSet:
        return _profileRow(
          title: "未登录",
          subtitle: "登录后可收藏、评论",
          action: _pill("登录 / 注册", primary: true, onTap: () => loginDialog(context)),
        );
      case LoginStatus.logging:
        return _profileRow(
          title: "登录中",
          subtitle: "正在同步账号",
          action: const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      case LoginStatus.loginSuccess:
        return _profileRow(
          titleWidget: CcText(
            selfInfo.username,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
          ),
          subtitle: dailySignStatusLabel(),
          onSubtitleTap: () => checkDailySignStatus(context, toast: true),
          avatar: Avatar(selfInfo.photo, size: 52),
        );
      case LoginStatus.loginField:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _profileRow(
              title: "登录失败",
              subtitle: "点击重试",
              action: _pill("重试", primary: true, onTap: () => loginDialog(context)),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: _pill("查看错误", danger: true, onTap: _showLoginError),
            ),
          ],
        );
    }
  }

  Widget _profileRow({
    String? title,
    Widget? titleWidget,
    required String subtitle,
    Widget? action,
    Widget? avatar,
    VoidCallback? onSubtitleTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        avatar ??
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: scheme.surface,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.person, size: 26, color: scheme.onSurfaceVariant),
            ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleWidget ??
                  Text(
                    title ?? "",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700),
                  ),
              const SizedBox(height: 3),
              GestureDetector(
                onTap: onSubtitleTap,
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
        if (action != null) action,
      ],
    );
  }

  Widget _pill(
    String label, {
    required VoidCallback onTap,
    bool primary = false,
    bool danger = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final bg = danger
        ? Colors.red.withValues(alpha: 0.12)
        : primary
            ? Colors.orange.shade700
            : scheme.surface;
    final fg = danger
        ? Colors.red.shade700
        : primary
            ? Colors.white
            : scheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(15),
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: onTap,
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: fg),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showLoginError() async {
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("登录失败"),
          content: SelectableText(loginMessage),
          actions: [
            MaterialButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text("确认"),
            ),
          ],
        );
      },
    );
  }
}
