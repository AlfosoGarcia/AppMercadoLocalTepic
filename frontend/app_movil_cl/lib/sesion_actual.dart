class SesionActual {
  static int? usuarioId;
  static String? nombre;
  static String? rol;
  static String? token;

  static void iniciar({
    required int id,
    required String nombreUsuario,
    required String rolUsuario,
    String? jwtToken,
  }) {
    usuarioId = id;
    nombre = nombreUsuario;
    rol = rolUsuario;
    token = jwtToken;
  }

  static Map<String, String> get headersAuth => {
        'Content-Type': 'application/json',
        if (token != null && token!.isNotEmpty)
          'Authorization': 'Bearer $token',
      };

  static void cerrar() {
    usuarioId = null;
    nombre = null;
    rol = null;
    token = null;
  }
}