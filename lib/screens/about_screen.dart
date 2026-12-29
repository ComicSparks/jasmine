import 'package:flutter/material.dart';
import 'package:jasmine/basic/commons.dart';
import 'package:jasmine/configs/onnx_models.dart';
import 'package:jasmine/configs/versions.dart';
import 'package:jasmine/screens/components/badge.dart';
import 'components/right_click_pop.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() {
    return _AboutState();
  }
}

class _AboutState extends State<AboutScreen> {
  @override
  Widget build(BuildContext context) {
    return rightClickPop(child: buildScreen(context), context: context);
  }

  Widget buildScreen(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("关于"),
      ),
      body: ListView(
        children: [
          Divider(
            thickness: 0.6,
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
          ),
          _buildLogo(),
          Divider(
            thickness: 0.6,
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
          ),
          _buildCurrentVersion(),
          if (onnxNotice != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text(onnxNotice!),
            ),
          Divider(
            thickness: 0.6,
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
          ),
          _buildNewestVersion(),
          if (latestVersion != null) _buildGotoGithub(),
          Divider(
            thickness: 0.6,
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
          ),
          _buildVersionText(),
          Divider(
            thickness: 0.6,
            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.08),
          ),
        ],
      ),
    );
  }

  Widget _buildLogo() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        double? width, height;
        if (constraints.maxWidth < constraints.maxHeight) {
          width = constraints.maxWidth / 3;
        } else {
          height = constraints.maxHeight / 3;
        }
        double l = width ?? height!;
        return Column(
          children: [
            Container(height: l / 4),
            SizedBox(
              width: l,
              height: l,
              child: ConstrainedBox(
                constraints: const BoxConstraints.expand(),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  child: Opacity(
                    opacity: 0.9,
                    child: Icon(Icons.abc,size: l,),
                  ),
                ),
              ),
            ),
            Container(height: l / 4),
          ],
        );
      },
    );
  }

  Widget _buildCurrentVersion() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      child: Text("当前版本 : ${currentVersion()}"),
    );
  }

  Widget _buildNewestVersion() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      child: Text.rich(TextSpan(
        children: [
          const TextSpan(text: "最新版本 : "),
          _buildNewestVersionSpan(),
        ],
      )),
    );
  }

  InlineSpan _buildNewestVersionSpan() {
    return WidgetSpan(
      child: Container(
        padding: const EdgeInsets.only(right: 20),
        child: VersionBadged(
          child: Text(
            "${latestVersion ?? "没有检测到新版本"}    ",
          ),
        ),
      ),
    );
  }

  Widget _buildGotoGithub() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      child: GestureDetector(
        child: const Text(
          "去下载地址",
          style: TextStyle(color: Colors.blue),
        ),
        onTap: () async {
          await openUrl(latestDownloadUrl());
        },
      ),
    );
  }

  Widget _buildVersionText() {
    var info = latestVersionInfo();
    if (info != null) {
      info = "更新内容\n\n$info";
    }
    return Container(
      padding: const EdgeInsets.all(20),
      child: SelectableText(info ?? ""),
    );
  }
}
