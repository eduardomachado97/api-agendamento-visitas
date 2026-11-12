import { Controller, Get } from '@nestjs/common';

// Único serviço do GesImo que ainda não tinha um /health — necessário tanto para o HEALTHCHECK do
// Dockerfile quanto para orquestradores de cloud (load balancer, k8s, etc.) saberem se o container
// está pronto para receber tráfego. Mantido simples (sem checar o banco) para igualar o padrão mais
// enxuto já usado em api-repasses.
@Controller('health')
export class HealthController {
  @Get()
  verificar() {
    return { status: 'ok', servico: 'api-agendamento-visitas' };
  }
}
