
import 'package:flutter/material.dart';

final GlobalKey<NavigatorState> appNavigatorKey =
	GlobalKey<NavigatorState>();

class AppRouteObserver extends RouteObserver<ModalRoute<void>> {
  Route<dynamic>? lastPoppedRoute;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    lastPoppedRoute = route;
    super.didPop(route, previousRoute);
  }
}

final AppRouteObserver routeObserver = AppRouteObserver();
