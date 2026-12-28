import '../domain/notice.dart';
import '../domain/ports.dart';

class SilentNotices implements NoticeSource {
  @override
  Future<List<ServiceNotice>> notices() async => const [];
}
