import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'sesion_actual.dart';

class ComercianteScreen extends StatefulWidget {
  const ComercianteScreen({super.key});

  @override
  State<ComercianteScreen> createState() => _ComercianteScreenState();
}

class _ComercianteScreenState extends State<ComercianteScreen>
    with SingleTickerProviderStateMixin {
  static const String baseUrl = 'http://localhost:5002/api';

  late TabController _tabController;

  List<dynamic> misProductos = [];
  bool cargandoProductos = true;
  String? errorProductos;

  List<dynamic> pedidosTienda = [];
  bool cargandoPedidos = true;
  String? errorPedidos;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    obtenerMisProductos();
    obtenerPedidosTienda();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> obtenerMisProductos() async {
    setState(() {
      cargandoProductos = true;
      errorProductos = null;
    });

    try {
      final String query = SesionActual.usuarioId != null
          ? '?comercianteId=${SesionActual.usuarioId}'
          : '';
      final response = await http.get(
        Uri.parse('$baseUrl/productos$query'),
        headers: SesionActual.headersAuth,
      );

      if (response.statusCode == 200) {
        setState(() {
          misProductos = json.decode(response.body);
          cargandoProductos = false;
        });
      } else {
        setState(() {
          errorProductos = 'Error del servidor: ${response.statusCode}';
          cargandoProductos = false;
        });
      }
    } catch (e) {
      setState(() {
        errorProductos = 'No se pudo conectar con la API en localhost:5002';
        cargandoProductos = false;
      });
    }
  }

  Future<void> obtenerPedidosTienda() async {
    setState(() {
      cargandoPedidos = true;
      errorPedidos = null;
    });

    try {
      final String query = SesionActual.usuarioId != null
          ? '?comercianteId=${SesionActual.usuarioId}'
          : '';
      final response = await http.get(
        Uri.parse('$baseUrl/pedidos$query'),
        headers: SesionActual.headersAuth,
      );

      if (response.statusCode == 200) {
        setState(() {
          pedidosTienda = json.decode(response.body);
          cargandoPedidos = false;
        });
      } else if (response.statusCode == 401 || response.statusCode == 403) {
        setState(() {
          errorPedidos =
              'Acceso denegado (${response.statusCode}): Token JWT inválido o sin rol Comerciante.';
          cargandoPedidos = false;
        });
      } else {
        setState(() {
          errorPedidos = 'Error del servidor: ${response.statusCode}';
          cargandoPedidos = false;
        });
      }
    } catch (e) {
      setState(() {
        errorPedidos = 'No se pudo conectar con la API en localhost:5002';
        cargandoPedidos = false;
      });
    }
  }

  Future<void> marcarEsperandoRepartidor(int pedidoId) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/pedidos/$pedidoId/estado'),
        headers: SesionActual.headersAuth,
        body: json.encode({'estado': 'Esperando repartidor'}),
      );

      if (response.statusCode == 200) {
        await obtenerPedidosTienda();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Pedido #$pedidoId listo • Ahora está Esperando repartidor'),
              backgroundColor: Colors.amber.shade900,
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('No autorizado o error (${response.statusCode})'),
              backgroundColor: Colors.red.shade700,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error de conexión con el servidor')),
        );
      }
    }
  }

  void abrirFormularioProducto({Map<String, dynamic>? productoEditar}) {
    final formKey = GlobalKey<FormState>();
    final nombreCtrl =
        TextEditingController(text: productoEditar?['nombre'] ?? '');
    final descCtrl =
        TextEditingController(text: productoEditar?['descripcion'] ?? '');
    final precioCtrl = TextEditingController(
      text: productoEditar != null ? '${productoEditar['precio']}' : '',
    );
    final stockCtrl = TextEditingController(
      text: productoEditar != null ? '${productoEditar['stock']}' : '',
    );

    bool guardando = false;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> guardar() async {
              if (!formKey.currentState!.validate()) return;
              setDialogState(() => guardando = true);

              final payload = {
                'nombre': nombreCtrl.text.trim(),
                'descripcion': descCtrl.text.trim(),
                'precio': double.tryParse(precioCtrl.text.trim()) ?? 0.0,
                'stock': int.tryParse(stockCtrl.text.trim()) ?? 0,
                'comercianteId': SesionActual.usuarioId,
                'nombreTienda': SesionActual.nombre ?? 'Tienda Local',
              };

              try {
                final http.Response response;
                if (productoEditar == null) {
                  response = await http.post(
                    Uri.parse('$baseUrl/productos'),
                    headers: SesionActual.headersAuth,
                    body: json.encode(payload),
                  );
                } else {
                  response = await http.put(
                    Uri.parse('$baseUrl/productos/${productoEditar['id']}'),
                    headers: SesionActual.headersAuth,
                    body: json.encode(payload),
                  );
                }

                if (response.statusCode == 200 || response.statusCode == 201) {
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  await obtenerMisProductos();
                  if (mounted) {
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      SnackBar(
                        content: Text(
                          productoEditar == null
                              ? 'Producto publicado correctamente'
                              : 'Producto actualizado',
                        ),
                        backgroundColor: Colors.green.shade700,
                      ),
                    );
                  }
                } else {
                  setDialogState(() => guardando = false);
                  if (mounted) {
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Error (${response.statusCode}): Verifica sesión de Comerciante',
                        ),
                        backgroundColor: Colors.red.shade700,
                      ),
                    );
                  }
                }
              } catch (e) {
                setDialogState(() => guardando = false);
              }
            }

            return AlertDialog(
              title: Text(
                productoEditar == null ? 'Nuevo Producto' : 'Editar Producto',
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nombreCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Nombre del producto',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Ingresa un nombre'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: descCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Descripción (ej. 1 kg, pieza, bolsa)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: precioCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Precio (\$ MXN)',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          final n = double.tryParse(v ?? '');
                          if (n == null || n <= 0) return 'Precio inválido';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: stockCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Stock disponible',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          final n = int.tryParse(v ?? '');
                          if (n == null || n < 0) return 'Cantidad inválida';
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      guardando ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Cancelar'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange.shade800,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: guardando ? null : guardar,
                  child: Text(guardando ? 'Guardando...' : 'Guardar'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _construirTabProductos() {
    if (cargandoProductos) {
      return const Center(child: CircularProgressIndicator());
    }

    if (errorProductos != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(errorProductos!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: obtenerMisProductos,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    if (misProductos.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inventory_2_outlined,
                size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            const Text(
              'Tu tienda aún no tiene productos publicados',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade800,
                foregroundColor: Colors.white,
              ),
              onPressed: () => abrirFormularioProducto(),
              icon: const Icon(Icons.add),
              label: const Text('Publicar primer producto'),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
      itemCount: misProductos.length,
      itemBuilder: (context, index) {
        final prod = misProductos[index];
        final double precio = (prod['precio'] as num).toDouble();
        final int stock = prod['stock'] ?? 0;

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.orange.shade100,
              child: Icon(Icons.store, color: Colors.orange.shade900),
            ),
            title: Text(
              prod['nombre'],
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              '${(prod['descripcion'] ?? '').toString().isNotEmpty ? '${prod['descripcion']} • ' : ''}\$${precio.toStringAsFixed(2)} • Stock: $stock',
            ),
            trailing: IconButton(
              tooltip: 'Editar precio o stock',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => abrirFormularioProducto(productoEditar: prod),
            ),
          ),
        );
      },
    );
  }

  Widget _construirTabPedidos() {
    if (cargandoPedidos) {
      return const Center(child: CircularProgressIndicator());
    }

    if (errorPedidos != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                errorPedidos!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: obtenerPedidosTienda,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    if (pedidosTienda.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.receipt_long_outlined,
                size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            const Text(
              'No tienes pedidos recibidos todavía',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: pedidosTienda.length,
      itemBuilder: (context, index) {
        final pedido = pedidosTienda[index];
        final int id = pedido['id'] ?? 0;
        final String cliente = pedido['clienteNombre'] ?? 'Cliente';
        final String direccion = pedido['direccionEntrega'] ?? '';
        final String estado = pedido['estado'] ?? 'Pendiente';
        final double subtotalTienda =
            (pedido['total'] as num?)?.toDouble() ?? 0.0;
        final List<dynamic> detalles = pedido['detalles'] ?? [];

        Color badgeBg = Colors.green.shade100;
        if (estado == 'Pendiente') {
          badgeBg = Colors.orange.shade100;
        } else if (estado == 'Esperando repartidor') {
          badgeBg = Colors.amber.shade100;
        } else if (estado == 'En camino') {
          badgeBg = Colors.blue.shade100;
        }

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Pedido #$id',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Chip(
                      label: Text(
                        estado,
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      backgroundColor: badgeBg,
                    ),
                  ],
                ),
                Text('Cliente: $cliente • $direccion',
                    style:
                        TextStyle(fontSize: 13, color: Colors.grey.shade700)),
                const Divider(),
                ...detalles.map((d) => Text(
                      '• ${d['cantidad']} x ${d['nombreProducto']} (\$${(d['precioUnitario'] as num).toStringAsFixed(2)} c/u)',
                      style: const TextStyle(fontSize: 14),
                    )),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tu venta: \$${subtotalTienda.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                    if (estado == 'Pendiente')
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber.shade800,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => marcarEsperandoRepartidor(id),
                        icon: const Icon(Icons.two_wheeler, size: 18),
                        label: const Text('Solicitar repartidor'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final String nombreTienda = SesionActual.nombre ?? 'Comerciante';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Tienda: $nombreTienda',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.orange.shade800,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: () {
              obtenerMisProductos();
              obtenerPedidosTienda();
            },
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: () {
              SesionActual.cerrar();
              Navigator.pushReplacementNamed(context, '/login');
            },
            icon: const Icon(Icons.logout),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: [
            Tab(
              icon: const Icon(Icons.inventory_2),
              text: 'Mis Productos (${misProductos.length})',
            ),
            Tab(
              icon: const Icon(Icons.shopping_bag),
              text: 'Pedidos (${pedidosTienda.length})',
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _construirTabProductos(),
          _construirTabPedidos(),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colors.orange.shade800,
        foregroundColor: Colors.white,
        onPressed: () => abrirFormularioProducto(),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo Producto'),
      ),
    );
  }
}