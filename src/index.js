const express    = require('express')
const cors       = require('cors')
const helmet     = require('helmet')
const rateLimit  = require('express-rate-limit')
require('dotenv').config()

const app = express()

/* ── Security ────────────────────────────────────────── */
app.use(helmet())

// CORS: acepta localhost en dev y el dominio de Vercel en producción
const ALLOWED_ORIGINS = [
  'http://localhost:5173',
  'http://localhost:4173',
  process.env.FRONTEND_URL,
].filter(Boolean)

app.use(cors({
  origin: (origin, cb) => {
    // Permite peticiones sin origin (ej. curl, Postman)
    if (!origin) return cb(null, true)
    // Permite cualquier subdominio de vercel.app y netlify.app
    if (
      ALLOWED_ORIGINS.includes(origin) ||
      /\.vercel\.app$/.test(origin) ||
      /\.netlify\.app$/.test(origin) ||
      /\.onrender\.com$/.test(origin)
    ) return cb(null, true)
    cb(new Error(`CORS bloqueado: ${origin}`))
  },
  credentials: true,
}))

const limiter = rateLimit({ windowMs: 15 * 60 * 1000, max: 200 })
app.use('/api/', limiter)

/* ── Body parser ─────────────────────────────────────── */
app.use(express.json({ limit: '10mb' }))  // 10mb para avatares base64

/* ── Routes ──────────────────────────────────────────── */
app.use('/api/auth',          require('./routes/auth'))
app.use('/api/accounts',      require('./routes/accounts'))
app.use('/api/daily-entries', require('./routes/dailyEntries'))
app.use('/api/withdrawals',   require('./routes/withdrawals'))
app.use('/api/dashboard',     require('./routes/dashboard'))
app.use('/api/ranking',       require('./routes/ranking'))
app.use('/api/challenges',    require('./routes/challenges'))
app.use('/api/activity',      require('./routes/activity'))
app.use('/api/profile',       require('./routes/profile'))

/* ── Health check ────────────────────────────────────── */
app.get('/api/health', (_, res) =>
  res.json({ status: 'ok', version: '2.0.0', timestamp: new Date().toISOString() })
)

/* ── Global error handler ────────────────────────────── */
app.use((err, req, res, _next) => {
  console.error('[ERROR]', err.message)
  res.status(err.status || 500).json({ error: err.message || 'Error interno del servidor' })
})

const PORT = process.env.PORT || 3001
app.listen(PORT, () =>
  console.log(`🚀 PropTracker API en http://localhost:${PORT}`)
)
