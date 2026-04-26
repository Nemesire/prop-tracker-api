const { Pool } = require('pg')
require('dotenv').config()

const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: process.env.NODE_ENV === 'production' ? { rejectUnauthorized: false } : false,
  max: 20,
  idleTimeoutMillis: 30_000,
  connectionTimeoutMillis: 2_000,
})

pool.on('connect', () => console.log('✅ PostgreSQL conectado'))
pool.on('error',  (err) => console.error('❌ PostgreSQL error:', err.message))

module.exports = pool
