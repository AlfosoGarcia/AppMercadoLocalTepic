using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using MercadoLocal.API.Data;
using MercadoLocal.API.Models;

namespace MercadoLocal.API.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    public class UsuariosController : ControllerBase
    {
        private readonly ApplicationDbContext _context;
        private readonly IConfiguration _config;
        private readonly ILogger<UsuariosController> _logger;
        private readonly PasswordHasher<Usuario> _passwordHasher = new();

        public UsuariosController(ApplicationDbContext context, IConfiguration config, ILogger<UsuariosController> logger)
        {
            _context = context;
            _config = config;
            _logger = logger;
        }

        [HttpPost("registro")]
        public async Task<IActionResult> Registrar([FromBody] Usuario nuevoUsuario)
        {
            if (string.IsNullOrWhiteSpace(nuevoUsuario.Email) || string.IsNullOrWhiteSpace(nuevoUsuario.PasswordHash))
                return BadRequest("Correo y contraseña obligatorios.");

            var existe = await _context.Usuarios.AnyAsync(u => u.Email == nuevoUsuario.Email);
            if (existe)
            {
                _logger.LogWarning("AUDITORÍA SEGURIDAD: Intento de registro duplicado para {Email}", nuevoUsuario.Email);
                return BadRequest("El correo ya está registrado.");
            }

            nuevoUsuario.Rol = string.IsNullOrWhiteSpace(nuevoUsuario.Rol) ? "Cliente" : nuevoUsuario.Rol;
            nuevoUsuario.PasswordHash = _passwordHasher.HashPassword(nuevoUsuario, nuevoUsuario.PasswordHash);

            _context.Usuarios.Add(nuevoUsuario);
            await _context.SaveChangesAsync();

            var token = GenerarTokenJwt(nuevoUsuario);
            _logger.LogInformation("AUDITORÍA SEGURIDAD: Nuevo usuario registrado ID={Id}, Rol={Rol}", nuevoUsuario.Id, nuevoUsuario.Rol);

            return Ok(new
            {
                id = nuevoUsuario.Id,
                nombre = nuevoUsuario.Nombre,
                email = nuevoUsuario.Email,
                rol = nuevoUsuario.Rol,
                token
            });
        }

        [HttpPost("login")]
        public async Task<IActionResult> Login([FromBody] LoginRequest req)
        {
            var usuario = await _context.Usuarios.FirstOrDefaultAsync(u => u.Email == req.Email);
            if (usuario == null)
            {
                _logger.LogWarning("AUDITORÍA SEGURIDAD: Login fallido (correo no encontrado) para {Email}", req.Email);
                return Unauthorized("Credenciales inválidas.");
            }

            bool valido = false;
            if (usuario.PasswordHash.StartsWith("AQAAAA"))
            {
                var resultado = _passwordHasher.VerifyHashedPassword(usuario, usuario.PasswordHash, req.Password);
                valido = resultado != PasswordVerificationResult.Failed;
            }
            else if (usuario.PasswordHash == req.Password)
            {
                // Migración automática de cuenta antigua en texto plano a hash PBKDF2
                usuario.PasswordHash = _passwordHasher.HashPassword(usuario, req.Password);
                await _context.SaveChangesAsync();
                valido = true;
            }

            if (!valido)
            {
                _logger.LogWarning("AUDITORÍA SEGURIDAD: Contraseña incorrecta para usuario {Email}", req.Email);
                return Unauthorized("Credenciales inválidas.");
            }

            var token = GenerarTokenJwt(usuario);
            _logger.LogInformation("AUDITORÍA SEGURIDAD: Inicio de sesión exitoso ID={Id}, Rol={Rol}", usuario.Id, usuario.Rol);

            return Ok(new
            {
                id = usuario.Id,
                nombre = usuario.Nombre,
                email = usuario.Email,
                rol = usuario.Rol,
                token
            });
        }

        private string GenerarTokenJwt(Usuario usuario)
        {
            var jwtKey = _config["Jwt:Key"] ?? "MercadoLocalTepic2026ClaveSecretaJWT!#987";
            var key = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtKey));
            var creds = new SigningCredentials(key, SecurityAlgorithms.HmacSha256);

            var claims = new[]
            {
                new Claim(ClaimTypes.NameIdentifier, usuario.Id.ToString()),
                new Claim(ClaimTypes.Name, usuario.Nombre),
                new Claim(ClaimTypes.Email, usuario.Email),
                new Claim(ClaimTypes.Role, usuario.Rol)
            };

            var token = new JwtSecurityToken(
                issuer: _config["Jwt:Issuer"] ?? "MercadoLocal.API",
                audience: _config["Jwt:Audience"] ?? "MercadoLocal.FlutterClient",
                claims: claims,
                expires: DateTime.UtcNow.AddMinutes(double.Parse(_config["Jwt:ExpireMinutes"] ?? "120")),
                signingCredentials: creds
            );

            return new JwtSecurityTokenHandler().WriteToken(token);
        }
    }

    public class LoginRequest
    {
        public string Email { get; set; } = string.Empty;
        public string Password { get; set; } = string.Empty;
    }
}