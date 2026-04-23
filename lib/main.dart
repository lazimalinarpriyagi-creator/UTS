import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SQLite App UTS',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const UserListPage(),
    );
  }
}

class UserModel {
  int? id;
  String name;
  int age;
  UserModel({this.id, required this.name, required this.age});

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'], 
      name: map['name'] ?? '', 
      age: map['age'] ?? 0
    );
  }

  Map<String, dynamic> toMap() {
    var map = <String, dynamic>{'name': name, 'age': age};
    if (id != null) map['id'] = id;
    return map;
  }
}

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    // Gunakan nama database baru 'user_uts_final.db' untuk menghindari konflik tabel lama
    String path = join(await getDatabasesPath(), 'user_uts_final.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            age INTEGER NOT NULL
          )
        ''');
      },
    );
  }

  Future<int> insert(UserModel user) async {
    final db = await database;
    return await db.insert('users', user.toMap());
  }

  Future<List<UserModel>> getUsers() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('users', orderBy: 'id DESC');
    return List.generate(maps.length, (i) => UserModel.fromMap(maps[i]));
  }

  Future<int> update(UserModel user) async {
    final db = await database;
    return await db.update('users', user.toMap(), where: 'id = ?', whereArgs: [user.id]);
  }

  Future<int> delete(int id) async {
    final db = await database;
    return await db.delete('users', where: 'id = ?', whereArgs: [id]);
  }
}

class UserListPage extends StatefulWidget {
  const UserListPage({super.key});

  @override
  State<UserListPage> createState() => _UserListPageState();
}

class _UserListPageState extends State<UserListPage> {
  final DatabaseHelper dbHelper = DatabaseHelper();
  List<UserModel> users = [];
  final TextEditingController nameC = TextEditingController();
  final TextEditingController ageC = TextEditingController();
  int? editId;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    final data = await dbHelper.getUsers();
    if (mounted) setState(() => users = data);
  }

  void showForm({int? id}) {
    editId = id;
    if (id != null) {
      final user = users.firstWhere((u) => u.id == id);
      nameC.text = user.name;
      ageC.text = user.age.toString();
    } else {
      nameC.clear();
      ageC.clear();
    }

    showModalBottomSheet(
      context: this.context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Nama Lengkap')),
              const SizedBox(height: 10),
              TextField(
                controller: ageC, 
                decoration: const InputDecoration(labelText: 'Umur'), 
                keyboardType: TextInputType.number
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => saveData(),
                  child: Text(editId == null ? 'TAMBAH DATA' : 'UPDATE DATA'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> saveData() async {
    final String name = nameC.text.trim();
    final String ageInput = ageC.text.trim();

    if (name.isEmpty || ageInput.isEmpty) {
      _showSnackBar('Nama dan Umur tidak boleh kosong!');
      return;
    }

    final int age = int.tryParse(ageInput) ?? 0;

    try {
      if (editId == null) {
        await dbHelper.insert(UserModel(name: name, age: age));
      } else {
        await dbHelper.update(UserModel(id: editId, name: name, age: age));
      }

      if (!mounted) return;
      Navigator.pop(this.context);
      loadData();
      _showSnackBar(editId == null ? 'Data berhasil masuk!' : 'Data berhasil diubah!');
    } catch (e) {
      _showSnackBar('Terjadi kesalahan: $e');
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(this.context).showSnackBar(SnackBar(content: Text(message)));
  }

  void confirmDelete(int id, String name) {
    showDialog(
      context: this.context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Hapus Data'),
          content: Text('Yakin ingin menghapus "$name"?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            ElevatedButton(
              onPressed: () async {
                await dbHelper.delete(id);
                if (!mounted) return;
                Navigator.pop(ctx);
                loadData();
                _showSnackBar('Data telah dihapus');
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SQLite CRUD - UTS'), 
        centerTitle: true,
        backgroundColor: Colors.blue, 
        foregroundColor: Colors.white
      ),
      body: users.isEmpty
          ? const Center(child: Text('Belum ada data mahasiswa'))
          : ListView.builder(
              itemCount: users.length,
              itemBuilder: (ctx, i) {
                final u = users[i];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile(
                    leading: CircleAvatar(child: Text(u.name.isNotEmpty ? u.name[0].toUpperCase() : '?')),
                    title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('Umur: ${u.age} tahun'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue), 
                          onPressed: () => showForm(id: u.id)
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red), 
                          onPressed: () => confirmDelete(u.id!, u.name)
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showForm(), 
        child: const Icon(Icons.person_add)
      ),
    );
  }
}