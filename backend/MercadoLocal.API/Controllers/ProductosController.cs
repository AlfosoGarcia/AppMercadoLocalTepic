using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using MercadoLocal.API.Data;
using MercadoLocal.API.Models;

namespace MercadoLocal.API.Controllers
{
    [ApiController]
    [Route("api/[controller]")]
    [Authorize]
    public class ProductosController : ControllerBase
    {
        private readonly ApplicationDbContext _context;
        private readonly ILogger<ProductosController> _logger;

        public ProductosController(ApplicationDbContext context, ILogger<ProductosController> logger)
        {
            _context = context;
            _logger = logger;
        }

        [HttpGet]
        public async Task<IActionResult> GetProductos([FromQuery] int? comercianteId)
        {
            var query = _context.Productos.AsQueryable();
            if (comercianteId.HasValue)
            {
                query = query.Where(p => p.ComercianteId == comercianteId.Value);
            }
            return Ok(await query.ToListAsync());
        }

        [HttpPost]
        [Authorize(Roles = "Comerciante")]
        public async Task<IActionResult> CrearProducto([FromBody] Producto producto)
        {
            if (string.IsNullOrWhiteSpace(producto.Nombre) || producto.Precio <= 0 || producto.Stock < 0)
                return BadRequest("Datos de producto inválidos.");

            _context.Productos.Add(producto);
            await _context.SaveChangesAsync();

            _logger.LogInformation("AUDITORÍA SEGURIDAD: Comerciante ID={ComId} publicó producto '{Nombre}' (Stock: {Stock})",
                producto.ComercianteId, producto.Nombre, producto.Stock);

            return CreatedAtAction(nameof(GetProductos), new { id = producto.Id }, producto);
        }

        [HttpPut("{id}")]
        [Authorize(Roles = "Comerciante")]
        public async Task<IActionResult> ActualizarProducto(int id, [FromBody] Producto actualizado)
        {
            var producto = await _context.Productos.FindAsync(id);
            if (producto == null) return NotFound();

            if (actualizado.Precio <= 0 || actualizado.Stock < 0)
                return BadRequest("Precio o stock inválido.");

            producto.Nombre = actualizado.Nombre;
            producto.Descripcion = actualizado.Descripcion;
            producto.Precio = actualizado.Precio;
            producto.Stock = actualizado.Stock;

            await _context.SaveChangesAsync();
            _logger.LogInformation("AUDITORÍA SEGURIDAD: Producto ID={ProdId} actualizado por Comerciante ID={ComId}",
                id, producto.ComercianteId);

            return Ok(producto);
        }
    }
}