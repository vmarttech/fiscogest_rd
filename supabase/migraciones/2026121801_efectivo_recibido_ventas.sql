-- Importe entregado en efectivo para reconstruir el cambio en la factura.
ALTER TABLE public.ventas
  ADD COLUMN IF NOT EXISTS efectivo_recibido double precision;
