/// 代理设置

import 'package:flutter/material.dart';

import '../basic/commons.dart';
import '../basic/methods.dart';

String _currentProxy = "";

Future<String?> initProxy() async {
  _currentProxy = await _readProxy();
  return null;
}

Future<String> _readProxy() async {
  try {
    return await methods.getProxy();
  } catch (_) {
    return _currentProxy;
  }
}

String currentProxyName() {
  return _currentProxy == "" ? "未设置" : _currentProxy;
}

Future<dynamic> inputProxy(BuildContext context) async {
  String? input = await displayTextInputDialog(
    context,
    src: _currentProxy,
    title: '代理服务器',
    hint: '请输入代理服务器',
    desc: " ( 例如 socks5://127.0.0.1:1080/ ) ",
  );
  if (input != null) {
    await methods.setProxy(input);
    _currentProxy = input;
  }
}

Widget proxySetting() {
  return const _ProxySetting();
}

class _ProxySetting extends StatefulWidget {
  const _ProxySetting();

  @override
  State<_ProxySetting> createState() => _ProxySettingState();
}

class _ProxySettingState extends State<_ProxySetting> {
  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final value = await _readProxy();
    if (!mounted) {
      return;
    }
    setState(() {
      _currentProxy = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: const Text("代理服务器"),
      subtitle: Text(currentProxyName()),
      onTap: () async {
        await inputProxy(context);
        if (mounted) {
          setState(() {});
        }
      },
    );
  }
}
