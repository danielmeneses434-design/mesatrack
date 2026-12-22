/**
 * The business "today" must follow the restaurant's clock, not the server's.
 * Set APP_TIMEZONE in backend/.env (IANA name). Defaults to the Philippines.
 */
const APP_TIMEZONE = process.env.APP_TIMEZONE || 'Asia/Manila';

/** Returns YYYY-MM-DD for [date] in APP_TIMEZONE. */
function businessDate(date = new Date()) {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: APP_TIMEZONE,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(date);
}

module.exports = { APP_TIMEZONE, businessDate };
