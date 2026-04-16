import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:sos_mesh_app/services/nearby_service.dart';
import 'package:sos_mesh_app/ui/home_screen.dart';

class PermissionGuard extends StatefulWidget {
  const PermissionGuard({super.key});

  @override
  State<PermissionGuard> createState() => _PermissionGuardState();
}

class _PermissionGuardState extends State<PermissionGuard> {
  bool _isChecking = true;
  List<String> _missingPermissions = [];

  @override
  void initState() {
    super.initState();
    _checkAndRequest();
  }

  Future<void> _checkAndRequest() async {
    setState(() {
      _isChecking = true;
      _missingPermissions = [];
    });

    List<Permission> permissions = [
      Permission.location,
      Permission.bluetoothScan,
      Permission.bluetoothAdvertise,
      Permission.bluetoothConnect,
      Permission.nearbyWifiDevices,
    ];

    Map<Permission, PermissionStatus> statuses = await permissions.request();

    List<String> missing = [];
    statuses.forEach((permission, status) {
      if (!status.isGranted) {
        missing.add(permission.toString().split('.').last);
      }
    });

    if (missing.isEmpty) {
      if (mounted) {
        // Start mesh service immediately
        context.read<NearbyService>().start();
        // Redirect to Home
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      }
    } else {
      setState(() {
        _isChecking = false;
        _missingPermissions = missing;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Colors.red[50],
      body: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.security_update_warning,
              size: 80,
              color: Colors.red,
            ),
            const SizedBox(height: 24),
            const Text(
              "Permissions Required",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              "This app needs the following permissions to create an offline mesh network:",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: _missingPermissions
                  .map(
                    (p) => Chip(
                      label: Text(p, style: const TextStyle(fontSize: 12)),
                      backgroundColor: Colors.red[100],
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                onPressed: _checkAndRequest,
                child: const Text("GRANT PERMISSIONS"),
              ),
            ),
            TextButton(
              onPressed: () => openAppSettings(),
              child: const Text("Open App Settings"),
            ),
          ],
        ),
      ),
    );
  }
}
