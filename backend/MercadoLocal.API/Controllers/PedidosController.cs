using System.Text.RegularExpressions;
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
    public class PedidosController : ControllerBase
    {
        private readonly ApplicationDbContext _context;
        private readonly ILogger<PedidosController> _logger;

        public PedidosController(ApplicationDbContext context, ILogger<PedidosController> logger)
        {
            _context = context;
            _logger = logger;
        }

        [HttpGet]
        public async Task<IActionResult> GetPedidos([FromQuery] int? clienteId, [FromQuery] int? comercianteId, [FromQuery] int? repartidorId)
        {
            var pedidos = await _context.Pedidos
                .Include(p => p.Detalles)
                .OrderByDescending(p => p.Id)
                .ToListAsync();

            if (clienteId.HasValue)
            {
                pedidos = pedidos.Where(p => p.ClienteId == clienteId.Value).ToList();
            }
            else if (comercianteId.HasValue)
            {
                pedidos = pedidos
                    .Where(p => p.Detalles.Any(d => d.ComercianteId == comercianteId.Value))
                    .Select(p => new Pedido
                    {
                        Id = p.Id,
                        ClienteId = p.ClienteId,
                        ClienteNombre = p.ClienteNombre,
                        DireccionEntrega = p.DireccionEntrega,
                        Telefono = p.Telefono,
                        Estado = p.Estado,
                        RepartidorId = p.RepartidorId,
                        RepartidorNombre = p.RepartidorNombre,
                        Detalles = p.Detalles.Where(d => d.ComercianteId == comercianteId.Value).ToList(),
                        Total = p.Detalles.Where(d => d.ComercianteId == comercianteId.Value).Sum(d => d.PrecioUnitario * d.Cantidad)
                    })
                    .ToList();
            }
            else if (repartidorId.HasValue)
            {
                pedidos = pedidos
                    .Where(p =>
                        (p.Estado == "Esperando repartidor" && p.RepartidorId == null) ||
                        p.RepartidorId == repartidorId.Value)
                    .ToList();
            }

            return Ok(pedidos);
        }

        [HttpPost]
        [Authorize(Roles = "Cliente")]
        public async Task<IActionResult> CrearPedido([FromBody] CrearPedidoRequest req)
        {
            if (req.Items == null || !req.Items.Any())
                return BadRequest("El pedido no contiene productos.");

            if (string.IsNullOrWhiteSpace(req.ClienteNombre) || string.IsNullOrWhiteSpace(req.DireccionEntrega))
                return BadRequest("Nombre y dirección de entrega son obligatorios.");

            if (string.IsNullOrWhiteSpace(req.Telefono) || !Regex.IsMatch(req.Telefono.Trim(), @"^\d{10}$"))
                return BadRequest("El teléfono debe contener exactamente 10 dígitos numéricos.");

            var pedido = new Pedido
            {
                ClienteId = req.ClienteId,
                ClienteNombre = req.ClienteNombre.Trim(),
                DireccionEntrega = req.DireccionEntrega.Trim(),
                Telefono = req.Telefono.Trim(),
                Estado = "Pendiente",
                Detalles = new List<DetallePedido>()
            };

            decimal total = 0;
            foreach (var item in req.Items)
            {
                var producto = await _context.Productos.FindAsync(item.ProductoId);
                if (producto == null || producto.Stock < item.Cantidad || item.Cantidad <= 0)
                    return BadRequest($"Stock insuficiente para el producto ID {item.ProductoId}.");

                producto.Stock -= item.Cantidad;
                var subtotal = producto.Precio * item.Cantidad;
                total += subtotal;

                pedido.Detalles.Add(new DetallePedido
                {
                    ProductoId = producto.Id,
                    NombreProducto = producto.Nombre,
                    Cantidad = item.Cantidad,
                    PrecioUnitario = producto.Precio,
                    ComercianteId = producto.ComercianteId,
                    NombreTienda = producto.NombreTienda
                });
            }

            pedido.Total = total;
            _context.Pedidos.Add(pedido);
            await _context.SaveChangesAsync();

            _logger.LogInformation("AUDITORÍA SEGURIDAD: Pedido #{PedidoId} creado por Cliente ID={ClienteId}, Total=${Total}",
                pedido.Id, pedido.ClienteId, pedido.Total);

            return CreatedAtAction(nameof(GetPedidos), new { pedidoId = pedido.Id }, new { pedidoId = pedido.Id, total = pedido.Total });
        }

        [HttpPut("{id}/estado")]
        [Authorize(Roles = "Comerciante,Repartidor")]
        public async Task<IActionResult> ActualizarEstado(int id, [FromBody] ActualizarEstadoRequest req)
        {
            var pedido = await _context.Pedidos.FindAsync(id);
            if (pedido == null) return NotFound("Pedido no encontrado.");

            if (req.RepartidorId.HasValue)
            {
                if (pedido.RepartidorId != null && pedido.RepartidorId != req.RepartidorId)
                    return BadRequest("Este pedido ya fue tomado por otro repartidor.");

                pedido.RepartidorId = req.RepartidorId;
                pedido.RepartidorNombre = req.RepartidorNombre;
            }

            pedido.Estado = req.Estado;
            await _context.SaveChangesAsync();

            _logger.LogInformation("AUDITORÍA SEGURIDAD: Pedido #{PedidoId} cambió a estado '{Estado}' (RepartidorId={RepId})",
                id, pedido.Estado, pedido.RepartidorId);

            return Ok(pedido);
        }
    }

    public class CrearPedidoRequest
    {
        public int? ClienteId { get; set; }
        public string ClienteNombre { get; set; } = string.Empty;
        public string DireccionEntrega { get; set; } = string.Empty;
        public string Telefono { get; set; } = string.Empty;
        public List<ItemPedidoRequest> Items { get; set; } = new();
    }

    public class ItemPedidoRequest
    {
        public int ProductoId { get; set; }
        public int Cantidad { get; set; }
    }

    public class ActualizarEstadoRequest
    {
        public string Estado { get; set; } = string.Empty;
        public int? RepartidorId { get; set; }
        public string? RepartidorNombre { get; set; }
    }
}