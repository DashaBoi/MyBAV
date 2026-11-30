import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'notification_api.dart';
class NotificationStore extends ChangeNotifier with WidgetsBindingObserver {
  final NotificationApi api;
  int unreadCount=0;
  bool _closed=false,_fetching=false;
  Timer? _timer;
  NotificationStore(String uid):api=NotificationApi(uid){
    WidgetsBinding.instance.addObserver(this);refresh();
    _timer=Timer.periodic(const Duration(seconds:30),(_){
      if(WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed)refresh();
    });
  }
  Future<void> refresh()async {
    if(_closed||_fetching)return;_fetching=true;
    try {final count=await api.count();if(!_closed){unreadCount=count;notifyListeners();}}
    catch(_){/* Keep the last known count; list/detail show a readable error if needed. */}
    finally{_fetching=false;}
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.resumed)refresh();}
  @override void dispose(){_closed=true;_timer?.cancel();WidgetsBinding.instance.removeObserver(this);super.dispose();}
}
