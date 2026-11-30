import React, { useState } from 'react';
import Sidebar from './Sidebar';
import Header from './Header';
import { PageHeader } from './ui';

const DashboardLayout = ({ eyebrow, title, description, actions, children }) => {
  const [sidebarOpen, setSidebarOpen] = useState(false);

  return (
    <div className="min-h-screen bg-app text-ink">
      <Sidebar open={sidebarOpen} onClose={() => setSidebarOpen(false)} />

      {sidebarOpen && (
        <div
          className="fixed inset-0 z-30 bg-black/50 backdrop-blur-sm md:hidden"
          onClick={() => setSidebarOpen(false)}
          aria-hidden="true"
        />
      )}

      <div className="md:pl-64">
        <Header onMenu={() => setSidebarOpen(true)} />
        <main className="mx-auto w-full max-w-[1440px] px-4 py-6 sm:px-6 lg:px-8 lg:py-8">
          {title && (
            <PageHeader
              eyebrow={eyebrow}
              title={title}
              description={description}
              actions={actions}
            />
          )}
          {children}
        </main>
      </div>
    </div>
  );
};

export default DashboardLayout;
