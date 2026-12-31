import 'package:event/event.dart';
import 'package:flutter/material.dart';

import '../basic/methods.dart';

const _propertyName = "hideMeShelfNav";
late bool _hideMeShelfNav;
final hideMeShelfNavEvent = Event();

Future<void> initHideMeShelfNav() async {
  _hideMeShelfNav = (await methods.loadProperty(_propertyName)) == "true";
}

bool currentHideMeShelfNav() {
  return _hideMeShelfNav;
}

Widget hideMeShelfNavSetting() {
  return StatefulBuilder(
    builder: (BuildContext context, void Function(void Function()) setState) {
      return SwitchListTile(
        value: _hideMeShelfNav,
        onChanged: (value) async {
          await methods.saveProperty(_propertyName, "$value");
          _hideMeShelfNav = value;
          hideMeShelfNavEvent.broadcast();
          setState(() {});
        },
        title: const Text("关闭我的页重复导航"),
      );
    },
  );
}
