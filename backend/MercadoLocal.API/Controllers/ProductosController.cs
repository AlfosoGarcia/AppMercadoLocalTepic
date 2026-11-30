using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using MercadoLocal.API.Data;
using MercadoLocal.API.Models;

namespace MercadoLocal.API.Controllers
{
    [Route("api/[controller]")]
    [ApiController]
    [Authorize] // Exige token JWT válido por defecto (ISO/IEC 27001 A.5 / A.8)
    public class ProductosController : ControllerBase
    {
        private readonly ApplicationDbContext _context;
        private readonly ILogger<ProductosController> _logger;

        public ProductosController(ApplicationDbContext context, ILogger<ProductosController> logger)
        {
            _context = context;
            _logger = logger;
        }

        // GET: api/productos (público para consulta de catálogo)
        [AllowAnonymous]
        [HttpGet]
        public async Task<ActionResult<IEnumerable<Producto>>> GetProductos([FromQuery] int? comercianteId)
        {
            var query = _context.Productos.AsQueryable();

            if (comercianteId.HasValue)
            {
                query = query.Where(p => p.ComercianteId == comercianteId.Value);
            }

            return await query.OrderByDescending(p => p.Id).ToListAsync();
        }

        // POST: api/productos (solo rol Comerciante autenticado)
        [Authorize(Roles = "Comerciante")]
        [HttpPost]
        public async Task<ActionResult<Producto>> PostProducto([FromBody] Producto producto)
        {
            if (string.IsNullOrWhiteSpace(producto.Nombre) || producto.Precio <= 0)
            {
                return BadRequest("El nombre y un precio mayor a 0 son obligatorios.");
            }

            var userIdToken = User.FindFirstValue(ClaimTypes.NameIdentifier);

            producto.Nombre = producto.Nombre.Trim();
            producto.Descripcion = producto.Descripcion?.Trim() ?? string.Empty;
            producto.NombreTienda = string.IsNullOrWhiteSpace(producto.NombreTienda)
                ? "Tienda Local"
                : producto.NombreTienda.Trim();

            _context.Productos.Add(producto);
            await _context.SaveChangesAsync();

            _logger.LogInformation(
                "AUDITORÍA INVENTARIO: Comerciante TokenID={TokenId} publicó ProductoID={ProdId} ({Nombre}) en {Tienda}",
                userIdToken, producto.Id, producto.Nombre, producto.NombreTienda);

            return Ok(producto);
        }

        // PUT: api/productos/5 (solo rol Comerciante autenticado)
        [Authorize(Roles = "Comerciante")]
        [HttpPut("{id}")]
        public async Task<IActionResult> PutProducto(int id, [FromBody] Producto productoActualizado)
        {
            var producto = await _context.Productos.FindAsync(id);
            if (producto == null)
            {
                return NotFound("Producto no encontrado.");
            }

            producto.Nombre = productoActualizado.Nombre.Trim();
            producto.Descripcion = productoActualizado.Descripcion?.Trim() ?? string.Empty;
            producto.Precio = productoActualizado.Precio;
            producto.Stock = productoActualizado.Stock;

            await _context.SaveChangesAsync();

            _logger.LogInformation(
                "AUDITORÍA INVENTARIO: ProductoID={ProdId} actualizado (Precio={Precio}, Stock={Stock})",
                producto.Id, producto.Precio, producto.Stock);

            return Ok(producto);
        }
    }
}