import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'sesion_actual.dart';

class RepartidorScreen extends StatefulWidget {
  const RepartidorScreen({super.key});

  @override
  State<RepartidorScreen> createState() => _RepartidorScreenState();
}

class _RepartidorScreenState extends State<RepartidorScreen> {
  static const String baseUrl = 'http://localhost:5002/api';

  List<dynamic> envios = [];
  bool cargando = true;
  String? errorMensaje;

  @override
  void initState() {
    super.initState();
    obtenerEnvios();
  }

  Future<void> obtenerEnvios() async {
    setState(() {
      cargando = true;
      errorMensaje = null;
    });

    try {
      final String query = SesionActual.usuarioId != null
          ? '?repartidorId=${SesionActual.usuarioId}'
          : '';
      final response = await http.get(
        Uri.parse('$baseUrl/pedidos$query'),
        headers: SesionActual.headersAuth,
      );

      if (response.statusCode == 200) {
        setState(() {
          envios = json.decode(response.body);
          cargando = false;
        });
      } else if (response.statusCode == 401 || response.statusCode == 403) {
        setState(() {
          errorMensaje =
              'Acceso denegado (${response.statusCode}): Inicia sesión con cuenta Repartidor.';
          cargando = false;
        });
      } else {
        setState(() {
          errorMensaje = 'Error del servidor: ${response.statusCode}';
          cargando = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMensaje = 'No se pudo conectar con la API en localhost:5002';
        cargando = false;
      });
    }
  }

  Future<void> actualizarEnvio(int pedidoId, String nuevoEstado) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/pedidos/$pedidoId/estado'),
        headers: SesionActual.headersAuth,
        body: json.encode({
          'estado': nuevoEstado,
          'repartidorId': SesionActual.usuarioId,
          'repartidorNombre': SesionActual.nombre ?? 'Repartidor Local',
        }),
      );

      if (response.statusCode == 200) {
        await obtenerEnvios();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                nuevoEstado == 'Entregado y Pagado'
                    ? 'Pedido #$pedidoId entregado y cobrado'
                    : 'Pedido #$pedidoId asignado a tu ruta (En camino)',
              ),
              backgroundColor: Colors.teal.shade700,
            ),
          );
        }
      } else {
        final msg = response.body.replaceAll('"', '');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Aviso (${response.statusCode}): $msg'),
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

  @override
  Widget build(BuildContext context) {
    final String nombreRepartidor = SesionActual.nombre ?? 'Repartidor';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Ruta: $nombreRepartidor',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.teal.shade700,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Actualizar envíos',
            onPressed: obtenerEnvios,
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
      ),
      body: cargando
          ? const Center(child: CircularProgressIndicator())
          : errorMensaje != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          errorMensaje!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.red),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: obtenerEnvios,
                          child: const Text('Reintentar'),
                        ),
                      ],
                    ),
                  ),
                )
              : envios.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.delivery_dining,
                              size: 64, color: Colors.grey.shade400),
                          const SizedBox(height: 12),
                          const Text(
                            'No hay envíos esperando repartidor por ahora',
                            style: TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: envios.length,
                      itemBuilder: (context, index) {
                        final pedido = envios[index];
                        final int id = pedido['id'] ?? 0;
                        final String cliente =
                            pedido['clienteNombre'] ?? 'Cliente';
                        final String direccion =
                            pedido['direccionEntrega'] ?? '';
                        final String telefono = pedido['telefono'] ?? '';
                        final String estado = pedido['estado'] ?? '';
                        final double total =
                            (pedido['total'] as num?)?.toDouble() ?? 0.0;
                        final int? repId = pedido['repartidorId'];
                        final List<dynamic> detalles =
                            pedido['detalles'] ?? [];

                        final bool esDisponible =
                            estado == 'Esperando repartidor' && repId == null;
                        final bool esEnMiRuta =
                            estado == 'En camino' &&
                                repId == SesionActual.usuarioId;

                        String etiquetaEstado = 'Entregado';
                        Color colorBadge = Colors.green.shade800;
                        Color fondoBadge = Colors.green.shade100;

                        if (esDisponible) {
                          etiquetaEstado = 'Esperando repartidor';
                          colorBadge = Colors.amber.shade900;
                          fondoBadge = Colors.amber.shade100;
                        } else if (esEnMiRuta) {
                          etiquetaEstado = 'En camino (Tu ruta)';
                          colorBadge = Colors.blue.shade900;
                          fondoBadge = Colors.blue.shade100;
                        }

                        return Card(
                          elevation: 2,
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Envío #$id',
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: fondoBadge,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        etiquetaEstado,
                                        style: TextStyle(
                                          color: colorBadge,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text('Cliente: $cliente'),
                                Text('Dirección: $direccion'),
                                Text('Teléfono: $telefono'),
                                const Divider(),
                                ...detalles.map((d) => Text(
                                      '• ${d['cantidad']} x ${d['nombreProducto']} (${d['nombreTienda'] ?? 'Tienda'})',
                                      style: const TextStyle(fontSize: 13),
                                    )),
                                const Divider(),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Cobrar: \$${total.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green,
                                      ),
                                    ),
                                    if (esDisponible)
                                      ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.teal.shade700,
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: () =>
                                            actualizarEnvio(id, 'En camino'),
                                        icon: const Icon(Icons.two_wheeler),
                                        label: const Text('Tomar envío'),
                                      )
                                    else if (esEnMiRuta)
                                      ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              Colors.green.shade700,
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: () => actualizarEnvio(
                                            id, 'Entregado y Pagado'),
                                        icon: const Icon(Icons.payments),
                                        label:
                                            const Text('Entregado y Pagado'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}