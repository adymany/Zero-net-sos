import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:sos_mesh_app/services/nearby_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _msgController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPermissions();
    });
  }

  Future<void> _checkPermissions() async {
    // List of permissions based on Android version
    List<Permission> permissionList = [];

    // Always Location for Nearby
    permissionList.add(Permission.location);

    // Android 12+ (API 31)
    permissionList.addAll([
      Permission.bluetoothScan,
      Permission.bluetoothAdvertise,
      Permission.bluetoothConnect,
    ]);

    // Android 13+ (API 33)
    permissionList.add(Permission.nearbyWifiDevices);

    Map<Permission, PermissionStatus> statuses = await permissionList.request();

    bool allGranted = true;
    List<String> missing = [];

    statuses.forEach((permission, status) {
      if (!status.isGranted) {
        allGranted = false;
        missing.add(permission.toString().split('.').last);
      }
    });

    if (allGranted) {
      if (mounted) {
        context.read<NearbyService>().start();
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Missing permissions: ${missing.join(', ')}"),
            action: SnackBarAction(
              label: "Settings",
              onPressed: () => openAppSettings(),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final nearbyService = context.watch<NearbyService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text("SOS Mesh Network"),
        backgroundColor: Colors.redAccent,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              nearbyService.stop();
              nearbyService.start();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Status Bar
          Container(
            padding: const EdgeInsets.all(8),
            color: Colors.grey[200],
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "User: ${nearbyService.userName}",
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text("Connected: ${nearbyService.connectedDevicesCount}"),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Mesh Status: "),
                    ElevatedButton.icon(
                      onPressed: _checkPermissions,
                      icon: const Icon(Icons.security),
                      label: const Text("Request Permissions"),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // SOS Input Area
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                TextField(
                  controller: _msgController,
                  decoration: const InputDecoration(
                    labelText: "Emergency Message",
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      if (_msgController.text.isNotEmpty) {
                        nearbyService.sendSOS(_msgController.text);
                        _msgController.clear();
                      }
                    },
                    child: const Text(
                      "BROADCAST SOS",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Divider(),
          const Padding(
            padding: EdgeInsets.all(8.0),
            child: Text(
              "Message Log (Newest First)",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),

          // Message List
          Expanded(
            child: ListView.builder(
              itemCount: nearbyService.messages.length,
              itemBuilder: (context, index) {
                final msg = nearbyService.messages[index];
                return ListTile(
                  leading: Icon(
                    msg.isSynced ? Icons.cloud_done : Icons.cloud_off,
                    color: msg.isSynced ? Colors.green : Colors.grey,
                  ),
                  title: Text(msg.content),
                  subtitle: Text(
                    "From: ${msg.senderId}\nID: ${msg.id.substring(0, 8)}...",
                  ),
                  isThreeLine: true,
                );
              },
            ),
          ),

          const Divider(),

          // Debug Logs (Collapsible or small)
          ExpansionTile(
            title: const Text("Debug Logs"),
            children: [
              Container(
                height: 150,
                color: Colors.black12,
                child: ListView.builder(
                  itemCount: nearbyService.logs.length,
                  itemBuilder: (context, index) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      child: Text(
                        nearbyService.logs[index],
                        style: const TextStyle(fontSize: 10),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
