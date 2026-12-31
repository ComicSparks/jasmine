import 'package:event/event.dart';

/// 从「我的」页跳到书架指定页签。
class ShelfTabEventArgs extends EventArgs {
  final int tab;

  ShelfTabEventArgs(this.tab);
}

final shelfTabEvent = Event<ShelfTabEventArgs>();

/// PageView 可能尚未创建书架页，先记下目标页签。
int? pendingShelfTab;

void goShelfTab(int tab) {
  pendingShelfTab = tab;
  shelfTabEvent.broadcast(ShelfTabEventArgs(tab));
}

int? takePendingShelfTab() {
  final tab = pendingShelfTab;
  pendingShelfTab = null;
  return tab;
}
