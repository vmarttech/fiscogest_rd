#!/usr/bin/env python3
import time
import logging
from datetime import datetime

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("sincronizador")

def iniciar_sincronizador():
    logger.info("✅ Sincronizador creado e iniciado")
    while True:
        logger.info(f"Sincronización activa: {datetime.now()}")
        time.sleep(30)

if __name__ == "__main__":
    iniciar_sincronizador()
