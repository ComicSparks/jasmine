import 'package:flutter/material.dart';
import '../basic/commons.dart';
import '../configs/versions.dart';
import 'components/content_loading.dart';
import '../configs/is_pro.dart';
import '../configs/login.dart';
import '../configs/network_shunts.dart';
import 'app_screen.dart';
import 'components/recommend_links_panel.dart';

const firstLoginScreen = FirstLoginScreen();

class FirstLoginScreen extends StatefulWidget {
  const FirstLoginScreen({Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => _FirstLoginScreenState();
}

class _FirstLoginScreenState extends State<FirstLoginScreen> {
  bool _logging = false;
  String _username = "";
  String _password = "";

  Widget _usernameField() {
    return ListTile(
      title: const Text("账号"),
      subtitle: Text(_username),
      onTap: () async {
        final input = await displayTextInputDialog(
          context,
          hint: "请输入账号",
          title: "账号",
          src: _username,
        );
        if (input != null) {
          setState(() {
            _username = input;
          });
        }
      },
    );
  }

  Widget _passwordField() {
    return ListTile(
      title: const Text("密码"),
      subtitle: Text(_password.isEmpty ? "" : '********'),
      onTap: () async {
        final input = await displayTextInputDialog(
          context,
          hint: "请输入密码",
          title: "密码",
          isPasswd: true,
          src: _password,
        );
        if (input != null) {
          setState(() {
            _password = input;
          });
        }
      },
    );
  }

  late final _saveButton = IconButton(
    onPressed: () async {
      setState(() {
        _logging = true;
      });
      await login(_username, _password, context);
      await reloadIsPro();
      if (loginStatus != LoginStatus.loginSuccess) {
        defaultToast(context, loginMessage);
        setState(() {
          _logging = false;
        });
      } else {
        Navigator.pushReplacement(context, MaterialPageRoute(
          builder: (BuildContext context) {
            return const AppScreen();
          },
        ));
      }
    },
    icon: const Icon(Icons.save),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("登录"),
        actions: _logging
            ? []
            : [
                TextButton(
                  onPressed: () => openSignupPage(context),
                  child: const Text("注册"),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Center(child: Text(currentVersion())),
                ),
                _saveButton,
              ],
      ),
      body: _logging ? _loading() : _form(),
    );
  }

  Widget _loading() {
    return const Center(child: ContentLoading());
  }

  Widget _form() {
    return ListView(
      children: [
        _usernameField(),
        _passwordField(),
        apiHostSetting(),
        cdnHostSetting(),
        updateShuntsSetting(),
        Container(
          padding: const EdgeInsets.all(15),
          child: const LoginAgreementHint(
            padding: EdgeInsets.zero,
          ),
        ),
        const RecommendLinksPanel(),
      ],
    );
  }
}
