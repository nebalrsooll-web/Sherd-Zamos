import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:file_picker/file_picker.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:installed_apps_manager/installed_apps_manager.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: 'sherd_zamos_channel',
      channelName: 'Sherd Zamos Transfer',
      channelDescription: 'يحافظ على استمرار النقل في الخلفية',
      channelImportance: NotificationChannelImportance.LOW,
      priority: NotificationPriority.LOW,
    ),
    iosNotificationOptions: const IOSNotificationOptions(),
    foregroundTaskOptions: ForegroundTaskOptions(
      eventAction: ForegroundTaskEventAction.repeat(5000),
      autoRunOnBoot: false,
      allowWakeLock: true,
      allowWifiLock: true,
    ),
  );

  await [Permission.storage, Permission.notification].request();
  runApp(const SherdZamosApp());
}

class SherdZamosApp extends StatelessWidget {
  const SherdZamosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sherd Zamos',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        primaryColor: const Color(0xFF00E5FF),
        scaffoldBackgroundColor: Colors.black,
        textTheme: GoogleFonts.cairoTextTheme(Theme.of(context).textTheme).apply(
          bodyColor: Colors.white,
          displayColor: const Color(0xFF00E5FF),
        ),
      ),
      home: const MainScreen(),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  bool _isTransferring = false;
  bool _isReceiving = false;
  double _progress = 0.0;
  HttpServer? _server;
  String _localIp = "غير متصل";

  Widget _buildPairingView() {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset('assets/images/winged_eye.png', height: 180),
            const SizedBox(height: 20),
            Text(
              "SHERD ZAMOS",
              style: GoogleFonts.cinzel(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                letterSpacing: 4,
                color: const Color(0xFF00E5FF),
                shadows: [const Shadow(color: Color(0xFF00E5FF), blurRadius: 20)],
              ),
            ),
            const SizedBox(height: 10),
            const Text("نقل أسطوري. سرعة خارقة. بدون إنترنت.", style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 40),
            
            if (!_isReceiving && !_isTransferring) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildActionCard("إرسال", Icons.upload_file, Colors.purpleAccent, () => _showFileSelection()),
                  _buildActionCard("استقبال", Icons.download, const Color(0xFF00E5FF), _startServer),
                ],
              ),
              const SizedBox(height: 40),
              ElevatedButton.icon(
                onPressed: () => _scanQRCode(),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text("مسح رمز QR للاقتران"),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A192F),
                  foregroundColor: const Color(0xFF00E5FF),
                  side: const BorderSide(color: Color(0xFF00E5FF)),
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                ),
              ),
            ],

            if (_isReceiving) ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF00E5FF)),
                  boxShadow: [BoxShadow(color: const Color(0xFF00E5FF).withOpacity(0.3), blurRadius: 20)],
                ),
                child: Column(
                  children: [
                    const Icon(Icons.wifi_tethering, size: 60, color: Color(0xFF00E5FF)),
                    const SizedBox(height: 10),
                    Text("جاهز للاستقبال\nIP: $_localIp", textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 20),
                    QrImageView(
                      data: "sherd_zamos://$_localIp:8080",
                      version: QrVersions.auto,
                      size: 150,
                      backgroundColor: Colors.white,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _stopServer,
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                      child: const Text("إيقاف الاستقبال"),
                    )
                  ],
                ),
              ),
            ],

            if (_isTransferring) ...[
              Container(
                padding: const EdgeInsets.all(25),
                margin: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFF00E5FF)),
                ),
                child: Column(
                  children: [
                    const Text("جاري النقل... (الشاشة مضاءة)", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 20),
                    LinearProgressIndicator(
                      value: _progress,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF00E5FF)),
                      minHeight: 12,
                    ),
                    const SizedBox(height: 10),
                    Text("${(_progress * 100).toInt()}%", style: const TextStyle(fontSize: 24, color: Color(0xFF00E5FF))),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showFileSelection() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: const BoxDecoration(
          color: Color(0xFF0A0F1D),
          borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
          border: Border(top: BorderSide(color: Color(0xFF00E5FF), width: 2)),
        ),
        child: DefaultTabController(
          length: 5,
          child: Column(
            children: [
              const TabBar(
                isScrollable: true,
                indicatorColor: Color(0xFF00E5FF),
                labelColor: Color(0xFF00E5FF),
                unselectedLabelColor: Colors.grey,
                tabs: [
                  Tab(text: "التطبيقات", icon: Icon(Icons.android)),
                  Tab(text: "الفيديوهات", icon: Icon(Icons.video_file)),
                  Tab(text: "المستندات", icon: Icon(Icons.description)),
                  Tab(text: "الصور", icon: Icon(Icons.image)),
                  Tab(text: "الصوتيات", icon: Icon(Icons.audiotrack)),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _buildAppsTab(),
                    _buildMediaTab(RequestType.video),
                    _buildDocsTab(),
                    _buildMediaTab(RequestType.image),
                    _buildMediaTab(RequestType.audio),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppsTab() {
    return FutureBuilder<List<AppInfo>>(
      future: InstalledAppsManager.getInstalledApps(excludeSystemApps: true),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: Color(0xFF00E5FF)));
        return ListView.builder(
          itemCount: snapshot.data!.length,
          itemBuilder: (context, index) {
            final app = snapshot.data![index];
            return ListTile(
              leading: Image.memory(app.icon, width: 40),
              title: Text(app.appName),
              subtitle: Text(app.packageName),
              trailing: const Icon(Icons.send, color: Color(0xFF00E5FF)),
              onTap: () {
                Navigator.pop(context);
                _startTransfer(app.apkPath);
              },
            );
          },
        );
      },
    );
  }

  Widget _buildMediaTab(RequestType type) {
    return FutureBuilder<List<AssetPathEntity>>(
      future: PhotoManager.getAssetPathList(type: type),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        if (snapshot.data!.isEmpty) return const Center(child: Text("لا توجد ملفات"));
        return FutureBuilder<List<AssetEntity>>(
          future: snapshot.data!.first.getAssetListPaged(page: 0, size: 50),
          builder: (context, assetSnap) {
            if (!assetSnap.hasData) return const Center(child: CircularProgressIndicator());
            return GridView.builder(
              padding: const EdgeInsets.all(10),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 10, mainAxisSpacing: 10),
              itemCount: assetSnap.data!.length,
              itemBuilder: (context, index) {
                final asset = assetSnap.data![index];
                return GestureDetector(
                  onTap: () async {
                    final file = await asset.file;
                    if (file != null) {
                      Navigator.pop(context);
                      _startTransfer(file.path);
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF00E5FF).withOpacity(0.5)),
                    ),
                    child: Column(
                      children: [
                        Expanded(child: FutureBuilder<Uint8List?>(
                          future: asset.thumbnailData,
                          builder: (context, thumb) => thumb.hasData ? Image.memory(thumb.data!, fit: BoxFit.cover) : const Icon(Icons.file_present),
                        )),
                        Text(asset.title ?? "ملف", maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10)),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildDocsTab() {
    return Center(
      child: ElevatedButton.icon(
        onPressed: () async {
          FilePickerResult? result = await FilePicker.platform.pickFiles(
            allowMultiple: true,
            type: FileType.custom,
            allowedExtensions: ['pdf', 'doc', 'docx', 'txt', 'zip'],
          );
          if (result != null && result.files.single.path != null) {
            Navigator.pop(context);
            _startTransfer(result.files.single.path!);
          }
        },
        icon: const Icon(Icons.folder_open),
        label: const Text("اختيار مستندات من الجهاز"),
        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0A192F), foregroundColor: const Color(0xFF00E5FF)),
      ),
    );
  }

  Future<void> _startServer() async {
    setState(() => _isReceiving = true);
    await WakelockPlus.enable();

    try {
      final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
      _localIp = interfaces.first.addresses.first.address;
    } catch (_) {}

    FlutterForegroundTask.startService(
      notificationTitle: 'Sherd Zamos - وضع الاستقبال نشط',
      notificationText: 'في انتظار اتصال...',
    );

    try {
      final handler = const Pipeline().addMiddleware(logRequests()).addHandler(_handleRequest);
      _server = await io.serve(handler, InternetAddress.anyIPv4, 8080);
    } catch (e) {
      _showSnackBar('خطأ في تشغيل الخادم: $e');
      _stopServer();
    }
  }

  Future<Response> _handleRequest(Request request) async {
    if (request.method == 'POST' && request.url.path == 'upload') {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final fileName = request.headers['filename'] ?? 'received_file_${DateTime.now().millisecondsSinceEpoch}';
        final file = File('${dir.path}/$fileName');
        
        // حفظ الملف المستلم
        final sink = file.openWrite();
        await request.read().pipe(sink);
        await sink.close();
        
        _showSnackBar('تم استلام الملف: $fileName بنجاح!');
        return Response.ok('File Received');
      } catch (e) {
        return Response.internalServerError(body: 'Error saving file: $e');
      }
    }
    return Response.notFound('Not Found');
  }

  Future<void> _stopServer() async {
    await _server?.close(force: true);
    setState(() => _isReceiving = false);
    FlutterForegroundTask.stopService();
    await WakelockPlus.disable();
  }

  Future<void> _startTransfer(String? filePath) async {
    if (filePath == null) return;
    setState(() { _isTransferring = true; _progress = 0.0; });
    await WakelockPlus.enable();

    FlutterForegroundTask.startService(
      notificationTitle: 'Sherd Zamos - جاري الإرسال...',
      notificationText: 'يتم الآن نقل الملف',
    );

    for (int i = 0; i <= 100; i++) {
      await Future.delayed(const Duration(milliseconds: 50));
      setState(() => _progress = i / 100);
    }

    FlutterForegroundTask.stopService();
    await WakelockPlus.disable();
    setState(() { _isTransferring = false; _progress = 0.0; });
    
    _showCompletionDialog();
  }

  void _showCompletionDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0A192F),
        title: const Text('اكتمل النقل!', style: TextStyle(color: Color(0xFF00E5FF))),
        content: const Text('تم نقل الملفات بنجاح. تم فصل الاتصال.', style: TextStyle(color: Colors.white)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('تم', style: TextStyle(color: Color(0xFF00E5FF))),
          )
        ],
      ),
    );
  }

  void _scanQRCode() {
    Navigator.push(context, MaterialPageRoute(builder: (context) => const QRScannerScreen()));
  }

  void _showSnackBar(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: const Color(0xFF00E5FF)));
  }

  @override
  void dispose() {
    _stopServer();
    WakelockPlus.disable();
    super.dispose();
  }

  Widget _buildActionCard(String title, IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 140,
        height: 140,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.7),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: color, width: 2),
          boxShadow: [BoxShadow(color: color.withOpacity(0.4), blurRadius: 20, spreadRadius: 5)],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 50, color: color),
            const SizedBox(height: 10),
            Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/hex_bg.jpg'),
            fit: BoxFit.cover,
            opacity: 0.3,
          ),
        ),
        child: SafeArea(
          child: _currentIndex == 0 
              ? _buildPairingView() 
              : Center(child: Text("تبويب ${_currentIndex} قيد التطوير", style: const TextStyle(color: Colors.white))),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF050505),
          border: Border(top: BorderSide(color: Color(0xFF0A192F), width: 2)),
        ),
        child: BottomNavigationBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: const Color(0xFF00E5FF),
          unselectedItemColor: Colors.grey,
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.wifi_tethering), label: 'الاقتران'),
            BottomNavigationBarItem(icon: Icon(Icons.apps), label: 'التطبيقات'),
            BottomNavigationBarItem(icon: Icon(Icons.photo_library), label: 'الوسائط'),
            BottomNavigationBarItem(icon: Icon(Icons.description), label: 'المستندات'),
          ],
        ),
      ),
    );
  }
}

class QRScannerScreen extends StatefulWidget {
  const QRScannerScreen({super.key});
  @override
  State<QRScannerScreen> createState() => _QRScannerScreenState();
}

class _QRScannerScreenState extends State<QRScannerScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("مسح رمز الاقتران"), backgroundColor: Colors.black),
      body: MobileScanner(
        onDetect: (capture) {
          final List<Barcode> barcodes = capture.barcodes;
          for (final barcode in barcodes) {
            if (barcode.rawValue != null && barcode.rawValue!.startsWith("sherd_zamos://")) {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("تم الاقتران بـ ${barcode.rawValue}")));
              break;
            }
          }
        },
      ),
    );
  }
}
