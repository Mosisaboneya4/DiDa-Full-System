import React, { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getRoutes, updateFare } from '../../api/authority';
import {
  Alert,
  Badge,
  Button,
  Card,
  CardHeader,
  EmptyState,
  Input,
  LoadingState,
  SearchInput,
  SortableTh,
  StatCard,
  Table,
  TableFilter,
  TableWrap,
  Td,
  Th,
  Tr,
} from '../../components/ui';
import { RouteIcon, TicketIcon, TrendingIcon } from '../../components/icons';
import { sortRows, toggleSort } from '../../lib/table';

const money = (value) => `ETB ${Number(value || 0).toFixed(2)}`;

const Fares = () => {
  const [routes, setRoutes] = useState([]);
  const [drafts, setDrafts] = useState({});
  const [loading, setLoading] = useState(true);
  const [updatingId, setUpdatingId] = useState(null);
  const [status, setStatus] = useState(null);
  const [query, setQuery] = useState('');
  const [fareFilter, setFareFilter] = useState('all');
  const [sort, setSort] = useState({ key: 'routeName', direction: 'asc' });

  useEffect(() => {
    const fetchRoutes = async () => {
      try {
        const response = await getRoutes();
        if (response.success) {
          setRoutes(response.data);
          setDrafts(
            Object.fromEntries(
              response.data.map((route) => [route._id, String(route.fareAmount ?? '')])
            )
          );
        }
      } catch (error) {
        console.error('Failed to fetch routes:', error);
        setStatus({ tone: 'error', message: 'Could not load route fares.' });
      } finally {
        setLoading(false);
      }
    };

    fetchRoutes();
  }, []);

  const handleFareUpdate = async (route) => {
    const nextFare = Number(drafts[route._id]);

    if (!Number.isFinite(nextFare) || nextFare < 0) {
      setStatus({ tone: 'error', message: 'Enter a valid non-negative fare amount.' });
      return;
    }

    setUpdatingId(route._id);
    setStatus(null);

    try {
      const response = await updateFare(route._id, nextFare);
      if (response.success) {
        setRoutes((current) =>
          current.map((item) =>
            item._id === route._id ? { ...item, fareAmount: nextFare } : item
          )
        );
        setDrafts((current) => ({ ...current, [route._id]: String(nextFare) }));
        setStatus({
          tone: 'success',
          message: `${route.routeName} fare updated to ${money(nextFare)}. It applies on the next tap.`,
        });
      }
    } catch (error) {
      console.error('Failed to update fare:', error);
      setStatus({
        tone: 'error',
        message: error.response?.data?.message || 'Failed to update fare.',
      });
    } finally {
      setUpdatingId(null);
    }
  };

  const averageFare = routes.length
    ? routes.reduce((sum, route) => sum + Number(route.fareAmount || 0), 0) / routes.length
    : 0;
  const highestFare = routes.reduce(
    (highest, route) => Math.max(highest, Number(route.fareAmount || 0)),
    0
  );

  const search = query.trim().toLowerCase();
  const filteredRoutes = routes.filter((route) => {
    const matchesSearch = [route.routeName, route.startStop, route.endStop].some((value) =>
      String(value || '').toLowerCase().includes(search)
    );
    const fare = Number(route.fareAmount || 0);
    const matchesFare =
      fareFilter === 'all' ||
      (fareFilter === 'low' && fare < 10) ||
      (fareFilter === 'medium' && fare >= 10 && fare <= 20) ||
      (fareFilter === 'high' && fare > 20);

    return matchesSearch && matchesFare;
  });

  const sortedRoutes = sortRows(filteredRoutes, sort, {
    routeName: (route) => route.routeName,
    path: (route) => `${route.startStop || ''} ${route.endStop || ''}`,
    fareAmount: (route) => Number(route.fareAmount || 0),
  });

  const handleSort = (key) => setSort((current) => toggleSort(current, key));

  return (
    <DashboardLayout
      eyebrow="Network"
      title="Fare management"
      description="Set the fare for each route. New fares are used by the next NFC tap, never by past trips."
      actions={<Badge tone="green" dot>Applies to next tap</Badge>}
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
            <StatCard
              label="Routes"
              value={routes.length}
              hint="Fare-controlled routes"
              icon={<RouteIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Average fare"
              value={money(averageFare)}
              hint="Across the network"
              icon={<TrendingIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Highest fare"
              value={money(highestFare)}
              hint="Most expensive route"
              icon={<TicketIcon className="h-4 w-4" />}
            />
          </div>

          <div className="mt-6 space-y-3">
            {status && <Alert tone={status.tone}>{status.message}</Alert>}

            <Card>
              <CardHeader
                title="Route fares"
                description="Current fare and the amount charged on the next completed tap."
                actions={
                  <div className="flex flex-wrap items-center gap-2">
                    <SearchInput
                      value={query}
                      onChange={(event) => setQuery(event.target.value)}
                      placeholder="Search routes..."
                      className="w-full sm:w-52"
                    />
                    <TableFilter
                      label="Filter fares by amount"
                      value={fareFilter}
                      onChange={(event) => setFareFilter(event.target.value)}
                      options={[
                        { value: 'all', label: 'All fares' },
                        { value: 'low', label: 'Under ETB 10' },
                        { value: 'medium', label: 'ETB 10 – 20' },
                        { value: 'high', label: 'Above ETB 20' },
                      ]}
                    />
                  </div>
                }
              />

              {sortedRoutes.length === 0 ? (
                <EmptyState
                  icon={<TicketIcon className="h-4 w-4" />}
                  title={routes.length === 0 ? 'No routes to price' : 'No matching routes'}
                  description={
                    routes.length === 0
                      ? 'Add routes first, then set a fare for each one.'
                      : 'Try a different search term or fare filter.'
                  }
                />
              ) : (
                <TableWrap>
                  <Table>
                    <thead>
                      <tr>
                        <SortableTh sortKey="routeName" sort={sort} onSort={handleSort}>
                          Route
                        </SortableTh>
                        <SortableTh sortKey="path" sort={sort} onSort={handleSort}>
                          Path
                        </SortableTh>
                        <SortableTh sortKey="fareAmount" sort={sort} onSort={handleSort}>
                          Current fare
                        </SortableTh>
                        <Th>New fare (ETB)</Th>
                        <Th className="text-right">Action</Th>
                      </tr>
                    </thead>
                    <tbody>
                      {sortedRoutes.map((route) => (
                        <Tr key={route._id}>
                          <Td>
                            <div className="flex items-center gap-2.5">
                              <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-md border border-line bg-surface-2 text-muted">
                                <RouteIcon className="h-3.5 w-3.5" />
                              </span>
                              <span className="font-medium text-ink">{route.routeName}</span>
                            </div>
                          </Td>
                          <Td className="whitespace-nowrap text-muted">
                            {route.startStop} → {route.endStop}
                          </Td>
                          <Td className="whitespace-nowrap">
                            <Badge tone="neutral">{money(route.fareAmount)}</Badge>
                          </Td>
                          <Td>
                            <div className="relative w-32">
                              <Input
                                type="number"
                                step="0.01"
                                min="0"
                                value={drafts[route._id] ?? ''}
                                onChange={(event) =>
                                  setDrafts((current) => ({
                                    ...current,
                                    [route._id]: event.target.value,
                                  }))
                                }
                                className="pr-12 tabular-nums"
                                aria-label={`New fare for ${route.routeName}`}
                              />
                              <span className="pointer-events-none absolute right-3 top-1/2 -translate-y-1/2 text-[11px] text-muted">
                                ETB
                              </span>
                            </div>
                          </Td>
                          <Td className="text-right">
                            <Button
                              variant="secondary"
                              size="sm"
                              onClick={() => handleFareUpdate(route)}
                              disabled={updatingId === route._id}
                            >
                              {updatingId === route._id ? 'Saving...' : 'Update fare'}
                            </Button>
                          </Td>
                        </Tr>
                      ))}
                    </tbody>
                  </Table>
                </TableWrap>
              )}
            </Card>
          </div>

          <div className="mt-4 flex items-start gap-2 rounded-lg border border-line bg-surface-2 px-4 py-3 text-xs text-muted">
            <TicketIcon className="mt-0.5 h-3.5 w-3.5 shrink-0 text-faint" />
            <p>
              Fare changes are applied to new taps immediately. A tap already in progress keeps
              the fare it started with, so records remain consistent.
            </p>
          </div>
        </>
      )}
    </DashboardLayout>
  );
};

export default Fares;
