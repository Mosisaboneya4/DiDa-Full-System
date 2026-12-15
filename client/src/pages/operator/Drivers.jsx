import { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getDrivers } from '../../api/operator';
import {
  Avatar,
  Badge,
  Card,
  CardHeader,
  EmptyState,
  LoadingState,
  SearchInput,
  StatCard,
  Table,
  TableWrap,
  Td,
  Th,
  Tr,
} from '../../components/ui';
import {
  BusIcon,
  IdCardIcon,
  TrendingIcon,
  UsersIcon,
} from '../../components/icons';

const Drivers = () => {
  const [drivers, setDrivers] = useState([]);
  const [loading, setLoading] = useState(true);
  const [query, setQuery] = useState('');

  useEffect(() => {
    const fetchDrivers = async () => {
      try {
        const response = await getDrivers();
        if (response.success) {
          setDrivers(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch drivers:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchDrivers();
  }, []);

  const search = query.trim().toLowerCase();
  const filteredDrivers = drivers.filter((driver) =>
    [driver.fullName, driver.email, driver.licenseNumber, driver.assignedBusId?.plateNumber].some(
      (value) => String(value || '').toLowerCase().includes(search)
    )
  );

  const onlineCount = drivers.filter((driver) => driver.isOnline).length;
  const assignedCount = drivers.filter((driver) => driver.assignedBusId).length;

  return (
    <DashboardLayout
      eyebrow="Fleet"
      title="Drivers"
      description="Driver accounts, online status, and the bus each driver is currently operating."
      actions={
        <>
          <Badge tone="neutral">{drivers.length} drivers</Badge>
        </>
      }
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <StatCard
              label="Total drivers"
              value={drivers.length}
              hint="Operator workforce"
              icon={<UsersIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Online now"
              value={onlineCount}
              hint="Accepting NFC taps"
              icon={<TrendingIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Assigned"
              value={assignedCount}
              hint="Linked to a bus"
              icon={<BusIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Offline"
              value={drivers.length - onlineCount}
              hint="Not on duty"
              icon={<IdCardIcon className="h-4 w-4" />}
            />
          </div>

          <Card className="mt-6">
            <CardHeader
              title="Driver roster"
              description={`${filteredDrivers.length} of ${drivers.length} drivers`}
              actions={
                <SearchInput
                  value={query}
                  onChange={(event) => setQuery(event.target.value)}
                  placeholder="Search drivers..."
                  className="w-full sm:w-64"
                />
              }
            />

            {filteredDrivers.length === 0 ? (
              <EmptyState
                icon={<UsersIcon className="h-4 w-4" />}
                title={drivers.length === 0 ? 'No drivers yet' : 'No matching drivers'}
                description={
                  drivers.length === 0
                    ? 'Driver accounts are created from the admin panel.'
                    : 'Try a different name, license number, or bus.'
                }
              />
            ) : (
              <TableWrap>
                <Table>
                  <thead>
                    <tr>
                      <Th>Driver</Th>
                      <Th>License number</Th>
                      <Th>Status</Th>
                      <Th>Assigned bus</Th>
                    </tr>
                  </thead>
                  <tbody>
                    {filteredDrivers.map((driver) => (
                      <Tr key={driver._id}>
                        <Td>
                          <div className="flex items-center gap-3">
                            <Avatar name={driver.fullName} />
                            <div className="min-w-0">
                              <p className="truncate text-[13px] font-medium text-ink">
                                {driver.fullName}
                              </p>
                              <p className="truncate text-xs text-muted">{driver.email}</p>
                            </div>
                          </div>
                        </Td>
                        <Td className="whitespace-nowrap font-mono text-xs text-muted">
                          {driver.licenseNumber || '—'}
                        </Td>
                        <Td>
                          <Badge tone={driver.isOnline ? 'green' : 'neutral'} dot>
                            {driver.isOnline ? 'Online' : 'Offline'}
                          </Badge>
                        </Td>
                        <Td>
                          {driver.assignedBusId ? (
                            <div className="flex items-center gap-2">
                              <BusIcon className="h-3.5 w-3.5 shrink-0 text-faint" />
                              <span className="font-mono text-[13px] text-ink">
                                {driver.assignedBusId.plateNumber}
                              </span>
                              <span className="text-xs text-muted">
                                · {driver.assignedBusId.capacity} seats
                              </span>
                            </div>
                          ) : (
                            <span className="text-xs text-muted">Unassigned</span>
                          )}
                        </Td>
                      </Tr>
                    ))}
                  </tbody>
                </Table>
              </TableWrap>
            )}
          </Card>
        </>
      )}
    </DashboardLayout>
  );
};

export default Drivers;
