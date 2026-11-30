using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using MercadoLocal.API.Data;
using MercadoLocal.API.Models;

namespace MercadoLocal.API.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    public class UsuariosController : ControllerBase
    {
        private readonly ApplicationDbContext _context;
        private readonly IConfiguration _configuration;
        private readonly ILogger<UsuariosController> _logger;
        private readonly PasswordHasher<Usuario> _passwordHasher = new();

        public UsuariosController(
            ApplicationDbContext context,
            IConfiguration configuration,
            ILogger<UsuariosController> logger)
        {
            _context = context;
            _configuration = configuration;
            _logger = logger;
        }

        // POST: api/usuarios/registro
        [AllowAnonymous]
        [HttpPost("registro")]
        public async Task<IActionResult> Registro([FromBody] RegistroUsuarioDto dto)
        {
            if (string.IsNullOrWhiteSpace(dto.Nombre) ||
                string.IsNullOrWhiteSpace(dto.Email) ||
                string.IsNullOrWhiteSpace(dto.Password))
            {
                return BadRequest("Todos los campos son obligatorios.");
            }

            var emailNormalizado = dto.Email.Trim().ToLower();
            var existe = await _context.Usuarios.AnyAsync(u => u.Email.ToLower() == emailNormalizado);
            if (existe)
            {
                _logger.LogWarning("AUDITORÍA SEGURIDAD: Intento de registro con correo duplicado ({Email})", emailNormalizado);
                return BadRequest("Este correo electrónico ya está registrado.");
            }

            var rolesPermitidos = new[] { "Cliente", "Comerciante", "Repartidor" };
            var rolValido = rolesPermitidos.Contains(dto.Rol) ? dto.Rol : "Cliente";

            var usuario = new Usuario
            {
                Nombre = dto.Nombre.Trim(),
                Email = emailNormalizado,
                Rol = rolValido
            };

            // Cifrado criptográfico con PBKDF2 + Salt aleatorio (ISO/IEC 27001 A.8.24)
            usuario.PasswordHash = _passwordHasher.HashPassword(usuario, dto.Password.Trim());

            _context.Usuarios.Add(usuario);
            await _context.SaveChangesAsync();

            var token = GenerarTokenJwt(usuario);

            _logger.LogInformation(
                "AUDITORÍA SEGURIDAD: Nuevo usuario registrado ID={UserId}, Email={Email}, Rol={Rol}",
                usuario.Id, usuario.Email, usuario.Rol);

            return Ok(new
            {
                id = usuario.Id,
                nombre = usuario.Nombre,
                email = usuario.Email,
                rol = usuario.Rol,
                token
            });
        }

        // POST: api/usuarios/login
        [AllowAnonymous]
        [HttpPost("login")]
        public async Task<IActionResult> Login([FromBody] LoginUsuarioDto dto)
        {
            if (string.IsNullOrWhiteSpace(dto.Email) || string.IsNullOrWhiteSpace(dto.Password))
            {
                return BadRequest("Ingresa correo y contraseña.");
            }

            var emailNormalizado = dto.Email.Trim().ToLower();
            var usuario = await _context.Usuarios
                .FirstOrDefaultAsync(u => u.Email.ToLower() == emailNormalizado);

            if (usuario == null)
            {
                _logger.LogWarning(
                    "AUDITORÍA SEGURIDAD: Inicio de sesión fallido (usuario no encontrado) para Email={Email}",
                    emailNormalizado);
                return Unauthorized("Credenciales inválidas.");
            }

            PasswordVerificationResult verificacion;
            try
            {
                verificacion = _passwordHasher.VerifyHashedPassword(
                    usuario, usuario.PasswordHash, dto.Password.Trim());
            }
            catch (FormatException)
            {
                // Compatibilidad con cuentas antiguas en texto plano: verifica y actualiza a hash PBKDF2
                if (usuario.PasswordHash == dto.Password.Trim())
                {
                    usuario.PasswordHash = _passwordHasher.HashPassword(usuario, dto.Password.Trim());
                    await _context.SaveChangesAsync();
                    verificacion = PasswordVerificationResult.Success;
                }
                else
                {
                    verificacion = PasswordVerificationResult.Failed;
                }
            }

            if (verificacion == PasswordVerificationResult.Failed)
            {
                _logger.LogWarning(
                    "AUDITORÍA SEGURIDAD: Contraseña incorrecta para UsuarioID={UserId}, Email={Email}",
                    usuario.Id, usuario.Email);
                return Unauthorized("Credenciales inválidas.");
            }

            var token = GenerarTokenJwt(usuario);

            _logger.LogInformation(
                "AUDITORÍA SEGURIDAD: Inicio de sesión exitoso UsuarioID={UserId}, Rol={Rol}",
                usuario.Id, usuario.Rol);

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
            var jwtKey = _configuration["Jwt:Key"]!;
            var key = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtKey));
            var creds = new SigningCredentials(key, SecurityAlgorithms.HmacSha256);

            var claims = new[]
            {
                new Claim(ClaimTypes.NameIdentifier, usuario.Id.ToString()),
                new Claim(ClaimTypes.Name, usuario.Nombre),
                new Claim(ClaimTypes.Email, usuario.Email),
                new Claim(ClaimTypes.Role, usuario.Rol)
            };

            var expiracionMinutos = int.TryParse(_configuration["Jwt:ExpireMinutes"], out var mins) ? mins : 120;

            var token = new JwtSecurityToken(
                issuer: _configuration["Jwt:Issuer"],
                audience: _configuration["Jwt:Audience"],
                claims: claims,
                expires: DateTime.UtcNow.AddMinutes(expiracionMinutos),
                signingCredentials: creds
            );

            return new JwtSecurityTokenHandler().WriteToken(token);
        }
    }

    public class RegistroUsuarioDto
    {
        public string Nombre { get; set; } = string.Empty;
        public string Email { get; set; } = string.Empty;
        public string Password { get; set; } = string.Empty;
        public string Rol { get; set; } = "Cliente";
    }

    public class LoginUsuarioDto
    {
        public string Email { get; set; } = string.Empty;
        public string Password { get; set; } = string.Empty;
    }
}