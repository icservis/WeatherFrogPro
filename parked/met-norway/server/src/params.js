// Strict checks of the caller's query. Only the values returned here are used further on.

const DECIMAL = /^-?\d{1,3}(\.\d{1,20})?$/;
const DATE = /^\d{4}-\d{2}-\d{2}$/;
const OFFSET = /^([+-])(\d{2}):(\d{2})$/;

export class BadInput extends Error {}

function value(query, name) {
  const found = query.get(name);
  if (found === null) throw new BadInput(`${name} is missing`);
  if (found.startsWith(' ')) {
    throw new BadInput(`${name} starts with a space: a bare + in a query means a space, send a plus sign as %2B`);
  }
  return found;
}

function coordinate(query, name, limit) {
  const text = value(query, name);
  if (!DECIMAL.test(text) || Math.abs(Number(text)) > limit) {
    throw new BadInput(`${name} must be a decimal number from -${limit} to ${limit}`);
  }
  // String(-0) is "0", so this also normalises negative zero.
  return String(Number(Number(text).toFixed(2)));
}

function calendarDate(query) {
  const text = value(query, 'date');
  const parsed = new Date(`${text}T00:00:00Z`);
  if (!DATE.test(text) || Number.isNaN(parsed.getTime()) || parsed.toISOString().slice(0, 10) !== text) {
    throw new BadInput('date must be a real date written as YYYY-MM-DD');
  }
  return text;
}

function utcOffset(query) {
  const text = value(query, 'offset');
  const match = OFFSET.exec(text);
  if (match) {
    const [, sign, hours, minutes] = match;
    const total = (sign === '-' ? -1 : 1) * (Number(hours) * 60 + Number(minutes));
    if (Number(minutes) < 60 && total >= -12 * 60 && total <= 14 * 60) {
      return total === 0 ? '+00:00' : text;
    }
  }
  throw new BadInput('offset must look like +01:00 or -03:30, from -12:00 to +14:00, with + sent as %2B');
}

function parse(queryString) {
  const query = new URLSearchParams(queryString);
  const names = [...query.keys()];
  if (new Set(names).size !== names.length) throw new BadInput('a parameter is repeated');
  return query;
}

export function forecastParams(queryString) {
  const query = parse(queryString);
  return { lat: coordinate(query, 'lat', 90), lon: coordinate(query, 'lon', 180) };
}

export function sunParams(queryString) {
  const query = parse(queryString);
  return {
    lat: coordinate(query, 'lat', 90),
    lon: coordinate(query, 'lon', 180),
    date: calendarDate(query),
    offset: utcOffset(query),
  };
}
