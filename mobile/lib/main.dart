import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'models/receipt.dart';
import 'services/database_service.dart';
import 'services/export_service.dart';
import 'services/ocr_service.dart';
import 'services/sync_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  if (SyncService.configured) {
    await Supabase.initialize(
      url: const String.fromEnvironment('SUPABASE_URL'),
      publishableKey: const String.fromEnvironment('SUPABASE_ANON_KEY'),
    );
  }
  runApp(const ReceiptFlowApp());
}

class ReceiptFlowApp extends StatelessWidget {
  const ReceiptFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF1D5135),
      brightness: Brightness.light,
    );
    return MaterialApp(
      title: 'ReceiptFlow',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: scheme,
        scaffoldBackgroundColor: const Color(0xFFF5F7F5),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
        ),
        cardTheme: const CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20)),
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Color(0xFFF7F9F7),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
            borderSide: BorderSide(color: Color(0xFFDDE5E0)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
            borderSide: BorderSide(color: Color(0xFFDDE5E0)),
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _receiptCount = 0;
  bool _syncing = false;
  String _syncLabel = '클라우드 연결';

  @override
  void initState() {
    super.initState();
    _refresh();
    if (SyncService.configured) {
      Supabase.instance.client.auth.onAuthStateChange.listen((event) {
        if (event.session != null) _sync();
      });
      if (Supabase.instance.client.auth.currentUser != null) _sync();
    }
  }

  Future<void> _refresh() async {
    final records = await DatabaseService.instance.list();
    if (mounted) setState(() => _receiptCount = records.length);
  }

  Future<void> _sync() async {
    if (_syncing) return;
    setState(() {
      _syncing = true;
      _syncLabel = '동기화 중';
    });
    try {
      final result = await SyncService.syncPending();
      if (!mounted) return;
      setState(() => _syncLabel = result.remaining == 0 ? '동기화 완료' : '${result.remaining}건 대기');
      await _refresh();
    } catch (error) {
      if (!mounted) return;
      setState(() => _syncLabel = '동기화 확인 필요');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$error')));
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _openSync() async {
    final client = SyncService.client;
    if (client == null) {
      _showSyncInfo(context, message: '이 APK에는 Supabase 설정이 포함되지 않았습니다.');
      return;
    }
    if (client.auth.currentUser == null) {
      await SyncService.signInWithGoogle();
      return;
    }
    await _sync();
  }

  Future<void> _openCamera() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const CameraScreen()));
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDDF7A8),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(
                      Icons.receipt_long,
                      color: Color(0xFF173C27),
                    ),
                  ),
                  const SizedBox(width: 13),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ReceiptFlow',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '영수증을 빠르고 안전하게 관리하세요',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF718078),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: _syncLabel,
                    onPressed: _syncing ? null : _openSync,
                    icon: Icon(_syncing ? Icons.cloud_sync : Icons.cloud_done_outlined),
                  ),
                ],
              ),
              const SizedBox(height: 38),
              const Text(
                '무엇을 할까요?',
                style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              const Text(
                '영수증 사진과 인식 결과는 휴대폰에 먼저 저장됩니다.',
                style: TextStyle(color: Color(0xFF6E7A72), height: 1.5),
              ),
              const SizedBox(height: 28),
              Expanded(
                child: Column(
                  children: [
                    _HomeActionCard(
                      color: const Color(0xFF193E29),
                      iconColor: const Color(0xFFDDF7A8),
                      icon: Icons.document_scanner_outlined,
                      title: '영수증 인식',
                      subtitle: '카메라로 촬영하고 AI OCR로 인식',
                      onTap: _openCamera,
                    ),
                    const SizedBox(height: 16),
                    _HomeActionCard(
                      color: Colors.white,
                      iconColor: const Color(0xFF235B3A),
                      icon: Icons.list_alt_rounded,
                      title: '영수증 내역',
                      subtitle: '$_receiptCount건 저장됨 · 날짜별 조회 및 내보내기',
                      darkText: true,
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const HistoryScreen(),
                          ),
                        );
                        await _refresh();
                      },
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2EC),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 20,
                      color: Color(0xFF336548),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'OCR은 기기에서 처리됩니다. Supabase 연결 후 회사 웹과 안전하게 동기화됩니다.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: Color(0xFF3E5B48),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeActionCard extends StatelessWidget {
  const _HomeActionCard({
    required this.color,
    required this.iconColor,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.darkText = false,
  });
  final Color color;
  final Color iconColor;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool darkText;

  @override
  Widget build(BuildContext context) {
    final foreground = darkText ? const Color(0xFF17241B) : Colors.white;
    return Expanded(
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 55,
                  height: 55,
                  decoration: BoxDecoration(
                    color: darkText
                        ? const Color(0xFFE9F2EC)
                        : Colors.white.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Icon(icon, color: iconColor, size: 29),
                ),
                const Spacer(),
                Text(
                  title,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: foreground.withValues(alpha: .65),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 15),
                Align(
                  alignment: Alignment.centerRight,
                  child: Icon(Icons.arrow_forward_rounded, color: foreground),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _controller;
  String? _error;
  bool _taking = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      final cameras = await availableCameras();
      final rear = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        rear,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) return;
      setState(() => _controller = controller);
    } catch (error) {
      if (mounted) setState(() => _error = '카메라를 열 수 없습니다.\n$error');
    }
  }

  Future<void> _takePicture() async {
    final controller = _controller;
    if (controller == null || _taking) return;
    setState(() => _taking = true);
    try {
      final shot = await controller.takePicture();
      final documents = await getApplicationDocumentsDirectory();
      final imageDirectory = Directory(p.join(documents.path, 'receipts'));
      await imageDirectory.create(recursive: true);
      final target = p.join(
        imageDirectory.path,
        'receipt_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await File(shot.path).copy(target);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ProcessingScreen(imagePath: target)),
      );
    } finally {
      if (mounted) setState(() => _taking = false);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (controller?.value.isInitialized == true)
            CameraPreview(controller!)
          else
            Center(
              child: _error == null
                  ? const CircularProgressIndicator(color: Color(0xFFDDF7A8))
                  : Padding(
                      padding: const EdgeInsets.all(30),
                      child: Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
            ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: .5),
                  Colors.transparent,
                  Colors.black.withValues(alpha: .65),
                ],
              ),
            ),
          ),
          Center(
            child: AspectRatio(
              aspectRatio: .67,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 35),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFDDF7A8), width: 2),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      _CameraButton(
                        icon: Icons.arrow_back,
                        onTap: () => Navigator.pop(context),
                      ),
                      const Expanded(
                        child: Column(
                          children: [
                            Text(
                              '영수증 촬영',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '가이드 안에 영수증을 맞춰주세요',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _CameraButton(
                        icon: Icons.flash_auto,
                        onTap: () async =>
                            controller?.setFlashMode(FlashMode.auto),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.only(bottom: 30),
                  child: GestureDetector(
                    onTap: _takePicture,
                    child: Container(
                      width: 78,
                      height: 78,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _taking
                              ? Colors.grey
                              : const Color(0xFFDDF7A8),
                        ),
                        child: _taking
                            ? const Padding(
                                padding: EdgeInsets.all(16),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.camera_alt,
                                color: Color(0xFF173C27),
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraButton extends StatelessWidget {
  const _CameraButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.black.withValues(alpha: .35),
    shape: const CircleBorder(),
    child: IconButton(
      onPressed: onTap,
      icon: Icon(icon, color: Colors.white),
    ),
  );
}

class ProcessingScreen extends StatefulWidget {
  const ProcessingScreen({super.key, required this.imagePath});
  final String imagePath;

  @override
  State<ProcessingScreen> createState() => _ProcessingScreenState();
}

class _ProcessingScreenState extends State<ProcessingScreen> {
  ReceiptRecord? _receipt;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    try {
      final receipt = await OcrService.recognize(widget.imagePath);
      if (!mounted) return;
      setState(() => _receipt = receipt);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _receipt = OcrService.parse(widget.imagePath, '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final receipt = _receipt;
    if (receipt != null) {
      return ReceiptConfirmScreen(receipt: receipt, ocrError: _error);
    }
    return Scaffold(
      backgroundColor: const Color(0xFF153623),
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                padding: const EdgeInsets.all(25),
                decoration: const BoxDecoration(
                  color: Colors.white10,
                  shape: BoxShape.circle,
                ),
                child: const CircularProgressIndicator(
                  color: Color(0xFFDDF7A8),
                  strokeWidth: 3,
                ),
              ),
              const SizedBox(height: 28),
              const Text(
                '영수증을 인식하고 있어요',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '사진 보정 · 한글 OCR · 금액 검증',
                style: TextStyle(color: Colors.white60),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReceiptConfirmScreen extends StatefulWidget {
  const ReceiptConfirmScreen({super.key, required this.receipt, this.ocrError});
  final ReceiptRecord receipt;
  final String? ocrError;

  @override
  State<ReceiptConfirmScreen> createState() => _ReceiptConfirmScreenState();
}

class _ReceiptConfirmScreenState extends State<ReceiptConfirmScreen> {
  late final TextEditingController _merchant;
  late final TextEditingController _business;
  late final TextEditingController _address;
  late final TextEditingController _total;
  late DateTime _paidAt;
  bool _saving = false;
  bool _verifyingBusiness = false;
  Map<String, dynamic>? _businessVerification;

  @override
  void initState() {
    super.initState();
    _merchant = TextEditingController(text: widget.receipt.merchantName);
    _business = TextEditingController(text: widget.receipt.businessNumber);
    _business.addListener(_clearBusinessVerification);
    _address = TextEditingController(text: widget.receipt.address);
    _total = TextEditingController(text: widget.receipt.total.toString());
    _paidAt = widget.receipt.paidAt;
  }

  void _clearBusinessVerification() {
    if (_businessVerification != null && mounted) {
      setState(() => _businessVerification = null);
    }
  }

  Future<void> _verifyBusiness() async {
    FocusScope.of(context).unfocus();
    setState(() => _verifyingBusiness = true);
    try {
      final result = await OcrService.verifyBusinessNumber(_business.text);
      if (!mounted) return;
      setState(() => _businessVerification = result);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    } finally {
      if (mounted) setState(() => _verifyingBusiness = false);
    }
  }

  @override
  void dispose() {
    _business.removeListener(_clearBusinessVerification);
    _merchant.dispose();
    _business.dispose();
    _address.dispose();
    _total.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    widget.receipt
      ..merchantName = _merchant.text.trim()
      ..businessNumber = _business.text.trim()
      ..address = _address.text.trim()
      ..total = int.tryParse(_total.text.replaceAll(',', '')) ?? 0
      ..paidAt = _paidAt
      ..syncStatus = 'local';
    await DatabaseService.instance.save(widget.receipt);
    try {
      await SyncService.syncPending();
    } catch (_) {
      // 로컬 저장은 항상 성공시키고 동기화는 홈에서 다시 시도합니다.
    }
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('영수증과 사진을 저장했습니다.')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '인식 결과 확인',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.file(
                File(widget.receipt.imagePath),
                height: 210,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              height: 120,
              decoration: BoxDecoration(
                color: const Color(0xFFE7EEE9),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.map_outlined, color: Color(0xFF37644A)),
                  const SizedBox(height: 7),
                  Text(
                    _address.text.isEmpty
                        ? '위치를 찾지 못했습니다'
                        : _address.text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF496153),
                    ),
                  ),
                  Text(
                    _address.text.isEmpty
                        ? '위치 없이도 수정하거나 등록할 수 있습니다'
                        : 'OpenStreetMap에서 확인한 위치',
                    style: const TextStyle(fontSize: 10, color: Colors.black38),
                  ),
                ],
              ),
            ),
            if (widget.ocrError != null) ...[
              const SizedBox(height: 14),
              const _Notice(text: '일부 OCR 처리가 완료되지 않았습니다. 내용을 직접 확인해주세요.'),
            ],
            const SizedBox(height: 22),
            _Field(label: '상호명', controller: _merchant),
            _Field(label: '사업자등록번호', controller: _business),
            Row(
              children: [
                Expanded(child: _BusinessVerificationBadge(result: _businessVerification)),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: _verifyingBusiness ? null : _verifyBusiness,
                  icon: _verifyingBusiness
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.verified_outlined, size: 18),
                  label: Text(_businessVerification == null ? '사업자번호 확인' : '재확인'),
                ),
              ],
            ),
            const SizedBox(height: 17),
            _Field(label: '주소', controller: _address, lines: 2),
            _Field(
              label: '결제금액',
              controller: _total,
              keyboardType: TextInputType.number,
              suffix: '원',
            ),
            const Text(
              '결제 날짜',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 7),
            ListTile(
              tileColor: const Color(0xFFF7F9F7),
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: Color(0xFFDDE5E0)),
                borderRadius: BorderRadius.circular(14),
              ),
              leading: const Icon(Icons.calendar_today_outlined, size: 19),
              title: Text(DateFormat('yyyy년 MM월 dd일').format(_paidAt)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                  initialDate: _paidAt,
                );
                if (picked != null) setState(() => _paidAt = picked);
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 54),
                  ),
                  child: const Text('취소'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 54),
                    backgroundColor: const Color(0xFF193E29),
                  ),
                  child: Text(_saving ? '저장 중...' : '등록하기'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    this.lines = 1,
    this.keyboardType,
    this.suffix,
  });
  final String label;
  final TextEditingController controller;
  final int lines;
  final TextInputType? keyboardType;
  final String? suffix;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 17),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 7),
        TextField(
          controller: controller,
          maxLines: lines,
          keyboardType: keyboardType,
          decoration: InputDecoration(suffixText: suffix),
        ),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF1E7),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(Icons.info_outline, size: 19, color: Color(0xFFA65C2E)),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
      ],
    ),
  );
}

class _BusinessVerificationBadge extends StatelessWidget {
  const _BusinessVerificationBadge({required this.result});
  final Map<String, dynamic>? result;

  @override
  Widget build(BuildContext context) {
    final value = result;
    if (value == null) {
      return const Text(
        '번호 확인 전 · 수정 후 다시 확인할 수 있습니다',
        style: TextStyle(fontSize: 11, color: Colors.black45),
      );
    }
    final checked = value['checked'] == true;
    final registered = value['registered'] == true;
    final status = value['status']?.toString() ?? '';
    final valid = checked && registered;
    return Row(
      children: [
        Icon(
          valid ? Icons.verified : Icons.warning_amber_rounded,
          size: 18,
          color: valid ? Colors.green : Colors.orange,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            valid
                ? '국세청 등록번호 확인 · ${status.isEmpty ? '상태 확인됨' : status}'
                : checked
                ? '국세청에 등록 상태를 확인할 수 없습니다'
                : '사업자번호 형식이 올바르지 않습니다',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: valid ? Colors.green.shade700 : Colors.orange.shade800,
            ),
          ),
        ),
      ],
    );
  }
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<ReceiptRecord> _receipts = [];
  DateTimeRange? _range;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final records = await DatabaseService.instance.list(
      from: _range?.start,
      to: _range?.end,
    );
    if (mounted) {
      setState(() {
        _receipts = records;
        _loading = false;
      });
    }
  }

  Future<void> _pickRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: _range,
    );
    if (range != null) {
      setState(() {
        _range = range;
        _loading = true;
      });
      await _load();
    }
  }

  void _showExport() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '내보내기 형식',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(
                '현재 필터된 ${_receipts.length}건을 내보냅니다.',
                style: const TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 18),
              for (final format in ['json', 'csv', 'xlsx'])
                ListTile(
                  leading: Icon(
                    format == 'json'
                        ? Icons.data_object
                        : Icons.table_chart_outlined,
                    color: const Color(0xFF245B3B),
                  ),
                  title: Text(
                    format.toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    Navigator.pop(context);
                    await ExportService.export(_receipts, format);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '영수증 내역',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
        actions: [
          IconButton(
            onPressed: _receipts.isEmpty ? null : _showExport,
            icon: const Icon(Icons.ios_share),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
              child: InkWell(
                onTap: _pickRange,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: const Color(0xFFDDE5E0)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.date_range_outlined, size: 20),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          _range == null
                              ? '전체 기간'
                              : '${DateFormat('yyyy.MM.dd').format(_range!.start)} — ${DateFormat('yyyy.MM.dd').format(_range!.end)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      const Icon(Icons.expand_more),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _receipts.isEmpty
                  ? const _EmptyHistory()
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                        itemCount: _receipts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, index) =>
                            _ReceiptTile(receipt: _receipts[index]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptTile extends StatelessWidget {
  const _ReceiptTile({required this.receipt});
  final ReceiptRecord receipt;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              File(receipt.imagePath),
              width: 68,
              height: 84,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                width: 68,
                height: 84,
                color: const Color(0xFFE9EEEA),
                child: const Icon(Icons.receipt_long),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  receipt.merchantName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 5),
                Text(
                  DateFormat('yyyy.MM.dd').format(receipt.paidAt),
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 9),
                Row(
                  children: [
                    Text(
                      '${NumberFormat('#,###').format(receipt.total)}원',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      receipt.syncStatus == 'synced'
                          ? Icons.cloud_done
                          : Icons.cloud_upload_outlined,
                      size: 17,
                      color: receipt.syncStatus == 'synced'
                          ? Colors.green
                          : Colors.orange,
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '수정',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ReceiptConfirmScreen(receipt: receipt),
              ),
            ),
            icon: const Icon(Icons.edit_outlined, size: 20),
          ),
        ],
      ),
    ),
  );
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();
  @override
  Widget build(BuildContext context) => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.receipt_long_outlined, size: 62, color: Color(0xFF9EAAA2)),
        SizedBox(height: 16),
        Text(
          '저장된 영수증이 없습니다',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        SizedBox(height: 6),
        Text('홈에서 영수증을 촬영해보세요', style: TextStyle(color: Colors.black45)),
      ],
    ),
  );
}

void _showSyncInfo(BuildContext context, {required String message}) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('클라우드 연결 대기'),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('확인'),
        ),
      ],
    ),
  );
}
