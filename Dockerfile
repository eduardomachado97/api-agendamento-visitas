FROM node:22-alpine

RUN apk add --no-cache openssl

WORKDIR /app

COPY package*.json ./
COPY prisma.config.ts ./
COPY prisma ./prisma/

# Adiciona uma URL dummy para a validação do Prisma durante o build
ENV DATABASE_URL="mysql://dummy:dummy@localhost:3306/dummy"

RUN npm install

RUN npx prisma generate

COPY . .

RUN npm run build

ENV NODE_ENV=production

# EXPOSE 3000 estava incorreto — main.ts cai em 3004 quando PORT não é definido
EXPOSE 3004

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 CMD node -e "fetch('http://localhost:' + (process.env.PORT || 3004) + '/health').then((response) => process.exit(response.ok ? 0 : 1)).catch(() => process.exit(1))"

CMD ["npm", "run", "start:prod"]